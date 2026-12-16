#import "AppDelegate.h"
#import <ServiceManagement/ServiceManagement.h>
#import <os/log.h>
#import "Localization.h"
#import "MenulinePrefs.h"
#import "HotkeyManager.h"
#import "UpdateChecker.h"
#import "SettingsWindowController.h"

// NSLog output is redacted as <private>; log publicly with os_log so `log show` can read it.
#define TBLog(fmt, ...) os_log(OS_LOG_DEFAULT, "%{public}s", [[NSString stringWithFormat:(fmt), ##__VA_ARGS__] UTF8String])

// How hiding works: status items for an arrow (toggle) and a "|" separator to its left.
// To hide, the separator is stretched so every icon to its left is pushed off screen.
// Users ⌘-drag icons to the left of the separator to choose which ones get hidden.
// An optional second separator further left marks an "always hidden" section: it stays
// stretched while the others are shown, until the user ⌥-clicks the arrow.
//
// Compatibility: this relies on macOS letting a status item be up to 10,000 points wide.
// That works from macOS 13 through 26. A future macOS could cap the width or lay the menu
// bar out differently; if so, Menuline needs another approach (see README, "Compatibility").

static NSString * const kDidSetupLoginKey = @"MenulineDidSetupLoginItem";
static NSString * const kNotchWarningSuppressedKey = @"MenulineNotchWarningSuppressed";
static NSString * const kPositionKeyPrefix = @"NSStatusItem Preferred Position ";
static NSString * const kHiddenBarDomain = @"com.dwarvesv.minimalbar";

static NSString * const kToggleName = @"menuline_toggle";
static NSString * const kSeparatorName = @"menuline_separator";
static NSString * const kAlwaysName = @"menuline_always";

static const CGFloat kExpandedLength = 20.0;
static const CGFloat kMaxStatusItemLength = 10000.0; // hard limit of NSStatusItem.length

typedef NS_ENUM(NSInteger, MenulineState) {
    MenulineStateCollapsed,   // icons left of | are hidden
    MenulineStateExpanded,    // shown, except the "always hidden" section
    MenulineStateShowAll,     // everything shown
};

@interface AppDelegate () <NSMenuDelegate> {
    NSStatusItem *_toggleItem;
    NSStatusItem *_separatorItem;
    NSStatusItem *_alwaysItem;
    NSTimer *_autoCollapseTimer;
    NSMenu *_menu;
    MenulineState _state;

    NSTrackingArea *_hoverArea;
    NSTimer *_hoverTimer;
    NSTimer *_hoverWatchTimer;
    BOOL _expandedByHover;
    NSInteger _hoverStrikes;

    NSUInteger _iconsBehindNotch;
    UpdateChecker *_updateChecker;
}
@end

@implementation AppDelegate

#pragma mark - Lifecycle

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    // Allow a single instance
    pid_t myPid = getpid();
    for (NSRunningApplication *other in [NSRunningApplication runningApplicationsWithBundleIdentifier:[NSBundle mainBundle].bundleIdentifier]) {
        if (other.processIdentifier != myPid && !other.isTerminated) {
            [NSApp terminate:nil];
            return;
        }
    }

    // Switching from Hidden Bar: on a fresh install, start from its layout.
    if (![self hasOwnLayout] && [self hiddenBarLayoutAvailable]) {
        [self copyHiddenBarLayout];
        TBLog(@"[Menuline] Imported the Hidden Bar layout on first launch");
    }

    // Create the arrow first, then the separators: later items go to the left, so they start in the right place.
    _toggleItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    _toggleItem.autosaveName = kToggleName;
    _toggleItem.behavior = 0; // don't allow ⌘-dragging it out of the menu bar to remove it
    _toggleItem.button.target = self;
    _toggleItem.button.action = @selector(onToggleClicked:);
    [_toggleItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    _toggleItem.button.toolTip = L(@"Menuline: click to hide or show, right-click for the menu");

    _separatorItem = [[NSStatusBar systemStatusBar] statusItemWithLength:kExpandedLength];
    _separatorItem.autosaveName = kSeparatorName;
    _separatorItem.behavior = 0;
    _separatorItem.button.image = [self separatorImage];
    _separatorItem.button.target = self;
    _separatorItem.button.action = @selector(onToggleClicked:);
    [_separatorItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    _separatorItem.button.toolTip = L(@"Hold ⌘ and drag icons left of this line to hide them");

    // Bring the items back if they were hidden (e.g. turned off in Settings)
    _toggleItem.visible = YES;
    _separatorItem.visible = YES;
    [self syncAlwaysHiddenItem];

    _hoverArea = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                              options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect
                                                owner:self userInfo:nil];
    [_toggleItem.button addTrackingArea:_hoverArea];

    _menu = [[NSMenu alloc] init];
    _menu.delegate = self;

    // First launch: turn on launch at login (can be turned off in Settings)
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults boolForKey:kDidSetupLoginKey]) {
        NSError *err = nil;
        if ([[SMAppService mainAppService] registerAndReturnError:&err]) {
            [defaults setBool:YES forKey:kDidSetupLoginKey];
            TBLog(@"[Menuline] Launch at login enabled");
        } else {
            TBLog(@"[Menuline] Enabling launch at login failed: %@", err);
        }
    }

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screensChanged:)
                                                 name:NSApplicationDidChangeScreenParametersNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(prefsChanged:)
                                                 name:MenulinePrefsDidChangeNotification object:nil];
    [self registerHotkey];

    __weak typeof(self) weakSelf = self;
    _updateChecker = [[UpdateChecker alloc] initWithRepository:@"tikacrazy/menuline" defaultsPrefix:@"Menuline"];
    SettingsWindowController *settings = [SettingsWindowController sharedController];
    settings.onCheckForUpdates = ^{ [weakSelf menuCheckForUpdates:nil]; };
    settings.onImportFromHiddenBar = ^{ [weakSelf importFromHiddenBarAfterConfirming]; };
    settings.canImportFromHiddenBar = ^BOOL{ return [weakSelf hiddenBarLayoutAvailable]; };

    [self setState:MenulineStateExpanded];

    // Wait for the menu bar to lay out its icons before checking and hiding
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        AppDelegate *s = weakSelf;
        if (!s) return;
        if (MenulinePrefs.collapseOnLaunch) [s setState:MenulineStateCollapsed];
        [s warnIfHiddenBarIsRunning];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        AppDelegate *s = weakSelf;
        if (s && MenulinePrefs.checkForUpdatesAutomatically) [s->_updateChecker checkInBackgroundIfDue];
    });
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    // Leave every icon visible
    _separatorItem.length = kExpandedLength;
    _alwaysItem.length = kExpandedLength;
}

- (void)prefsChanged:(NSNotification *)note {
    [self syncAlwaysHiddenItem];
    [self registerHotkey];
    [self setState:_state];
}

#pragma mark - Status items

- (void)syncAlwaysHiddenItem {
    if (MenulinePrefs.alwaysHiddenEnabled && !_alwaysItem) {
        _alwaysItem = [[NSStatusBar systemStatusBar] statusItemWithLength:kExpandedLength];
        _alwaysItem.autosaveName = kAlwaysName;
        _alwaysItem.behavior = 0;
        _alwaysItem.visible = YES;
        _alwaysItem.button.image = [self alwaysSeparatorImage];
        _alwaysItem.button.target = self;
        _alwaysItem.button.action = @selector(onToggleClicked:);
        [_alwaysItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
        _alwaysItem.button.toolTip = L(@"Icons left of this line stay hidden until you ⌥-click the arrow");
    } else if (!MenulinePrefs.alwaysHiddenEnabled && _alwaysItem) {
        [[NSStatusBar systemStatusBar] removeStatusItem:_alwaysItem];
        _alwaysItem = nil;
    }
}

#pragma mark - Hide / show

- (CGFloat)collapsedLength {
    // The menu bar repeats on every display, so cover the widest one
    CGFloat widest = 0;
    for (NSScreen *s in [NSScreen screens]) {
        widest = MAX(widest, s.frame.size.width);
    }
    if (widest <= 0) widest = 1728;
    return MAX(500.0, MIN(widest * 2.0, kMaxStatusItemLength));
}

// Item a must be left of item b. Unknown positions count as fine.
- (BOOL)item:(NSStatusItem *)a isLeftOf:(NSStatusItem *)b {
    NSWindow *wa = a.button.window, *wb = b.button.window;
    if (!wa || !wb) return NO;
    CGFloat ax = NSMaxX(wa.frame), bx = NSMinX(wb.frame);
    if (ax <= 0 || bx <= 0) return YES;
    return ax <= bx + 1.0;
}

// The separator must be left of the arrow, or stretching it would hide the arrow too.
- (BOOL)isArrangementValid {
    return [self item:_separatorItem isLeftOf:_toggleItem];
}

- (BOOL)isAlwaysArrangementValid {
    return !_alwaysItem || [self item:_alwaysItem isLeftOf:_separatorItem];
}

- (void)setState:(MenulineState)state {
    [_autoCollapseTimer invalidate];
    _autoCollapseTimer = nil;

    if (state == MenulineStateCollapsed && ![self isArrangementValid]) {
        TBLog(@"[Menuline] The | line is right of the arrow; not hiding so the arrow stays visible.");
        NSBeep();
        state = MenulineStateExpanded;
    }
    if (!_alwaysItem && state == MenulineStateShowAll) state = MenulineStateExpanded;
    // "Always hidden" needs its line left of the | line; otherwise show everything.
    BOOL alwaysOK = [self isAlwaysArrangementValid];
    _state = state;

    switch (state) {
        case MenulineStateCollapsed:
            _separatorItem.length = [self collapsedLength];
            _separatorItem.button.image = nil;
            _alwaysItem.length = kExpandedLength;
            _alwaysItem.button.image = nil;
            break;
        case MenulineStateExpanded:
            _separatorItem.length = kExpandedLength;
            _separatorItem.button.image = [self separatorImage];
            _alwaysItem.length = alwaysOK ? [self collapsedLength] : kExpandedLength;
            _alwaysItem.button.image = alwaysOK ? nil : [self alwaysSeparatorImage];
            break;
        case MenulineStateShowAll:
            _separatorItem.length = kExpandedLength;
            _separatorItem.button.image = [self separatorImage];
            _alwaysItem.length = kExpandedLength;
            _alwaysItem.button.image = [self alwaysSeparatorImage];
            break;
    }

    if (state == MenulineStateCollapsed) {
        [self stopHoverWatch];
    } else {
        [self scheduleAutoCollapse];
        [self scheduleNotchCheck];
    }
    [self updateToggleIcon];
    TBLog(@"[Menuline] State %@ (| length %.0f, ‖ length %.0f)", @[@"hidden", @"shown", @"all shown"][state], _separatorItem.length, _alwaysItem.length);
}

- (void)scheduleAutoCollapse {
    NSInteger seconds = MenulinePrefs.autoCollapseSeconds;
    if (seconds <= 0) return;
    __weak typeof(self) weakSelf = self;
    _autoCollapseTimer = [NSTimer scheduledTimerWithTimeInterval:seconds repeats:NO block:^(NSTimer *t) {
        __strong typeof(weakSelf) self_ = weakSelf;
        if (!self_) return;
        // If a menu is open, wait instead of hiding mid-interaction
        if ([NSEvent pressedMouseButtons] != 0 || [self_ isAnyMenuOpen]) {
            [self_ scheduleAutoCollapse];
            return;
        }
        [self_ setState:MenulineStateCollapsed];
    }];
}

- (void)updateToggleIcon {
    // Hidden: arrow points left (click to expand). Shown: points right (click to collapse).
    NSString *symbol = (_state == MenulineStateCollapsed) ? @"chevron.left" : @"chevron.right";
    if (_state == MenulineStateShowAll) symbol = @"chevron.right.2";
    NSImageSymbolConfiguration *cfg = [NSImageSymbolConfiguration configurationWithPointSize:13 weight:NSFontWeightSemibold];
    NSImage *img = [[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:@"Menuline"] imageWithSymbolConfiguration:cfg];
    img.template = YES;
    _toggleItem.button.image = img;
}

- (NSImage *)separatorImage {
    static NSImage *img = nil;
    if (!img) {
        img = [NSImage imageWithSize:NSMakeSize(8, 16) flipped:NO drawingHandler:^BOOL(NSRect r) {
            [[NSColor blackColor] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(3.25, 1, 1.5, 14) xRadius:0.75 yRadius:0.75] fill];
            return YES;
        }];
        img.template = YES;
    }
    return img;
}

// Two thin, fainter lines: the edge of the "always hidden" section.
- (NSImage *)alwaysSeparatorImage {
    static NSImage *img = nil;
    if (!img) {
        img = [NSImage imageWithSize:NSMakeSize(10, 16) flipped:NO drawingHandler:^BOOL(NSRect r) {
            [[NSColor colorWithWhite:0 alpha:0.55] setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(2.5, 2, 1.25, 12) xRadius:0.6 yRadius:0.6] fill];
            [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(6.25, 2, 1.25, 12) xRadius:0.6 yRadius:0.6] fill];
            return YES;
        }];
        img.template = YES;
    }
    return img;
}

- (void)screensChanged:(NSNotification *)note {
    [self setState:_state];
}

#pragma mark - Keyboard shortcut

- (void)registerHotkey {
    HotkeyManager *hk = [HotkeyManager shared];
    [hk unregisterAll];
    NSInteger code = MenulinePrefs.hotkeyKeyCode;
    if (code < 0) return;
    __weak typeof(self) weakSelf = self;
    if (![hk registerKeyCode:(UInt32)code modifiers:MenulinePrefs.hotkeyModifiers handler:^{ [weakSelf toggleFromShortcut]; }]) {
        TBLog(@"[Menuline] The shortcut %@ is used by another app",
              [HotkeyManager displayStringForKeyCode:(UInt32)code modifiers:MenulinePrefs.hotkeyModifiers]);
    }
}

- (void)toggleFromShortcut {
    _expandedByHover = NO;
    [self setState:(_state == MenulineStateCollapsed ? MenulineStateExpanded : MenulineStateCollapsed)];
}

#pragma mark - Show on hover

- (void)mouseEntered:(NSEvent *)event {
    if (!MenulinePrefs.showOnHover || _state != MenulineStateCollapsed) return;
    [_hoverTimer invalidate];
    __weak typeof(self) weakSelf = self;
    _hoverTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:NO block:^(NSTimer *t) {
        AppDelegate *s = weakSelf;
        if (!s || s->_state != MenulineStateCollapsed) return;
        [s setState:MenulineStateExpanded];
        s->_expandedByHover = YES;
        [s startHoverWatch];
    }];
}

- (void)mouseExited:(NSEvent *)event {
    [_hoverTimer invalidate];
    _hoverTimer = nil;
}

// While shown by hovering, hide again once the pointer has left the menu bar
// (and no menu from a menu bar icon is open).
- (void)startHoverWatch {
    [_hoverWatchTimer invalidate];
    _hoverStrikes = 0;
    __weak typeof(self) weakSelf = self;
    _hoverWatchTimer = [NSTimer scheduledTimerWithTimeInterval:0.4 repeats:YES block:^(NSTimer *t) {
        [weakSelf hoverWatchTick];
    }];
}

- (void)stopHoverWatch {
    [_hoverWatchTimer invalidate];
    _hoverWatchTimer = nil;
    _expandedByHover = NO;
}

- (void)hoverWatchTick {
    if (!_expandedByHover || _state == MenulineStateCollapsed) {
        [self stopHoverWatch];
        return;
    }
    if ([self isPointerInMenuBar] || [self isAnyMenuOpen] || [NSEvent pressedMouseButtons] != 0) {
        _hoverStrikes = 0;
        return;
    }
    if (++_hoverStrikes >= 2) {
        [self setState:MenulineStateCollapsed];
    }
}

- (BOOL)isPointerInMenuBar {
    NSPoint p = [NSEvent mouseLocation];
    for (NSScreen *s in [NSScreen screens]) {
        if (!NSPointInRect(p, s.frame)) continue;
        CGFloat barHeight = MAX(NSMaxY(s.frame) - NSMaxY(s.visibleFrame), [NSStatusBar systemStatusBar].thickness);
        return p.y >= NSMaxY(s.frame) - barHeight - 4.0;
    }
    return NO;
}

// A menu from any app is open (menus are windows at the pop-up menu level).
// Ignore invisible / 1px helper windows (e.g. Cloudflare WARP keeps a 20x1 alpha=0 window at layer 101).
- (BOOL)isAnyMenuOpen {
    CFArrayRef list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
    if (!list) return NO;
    BOOL open = NO;
    for (NSDictionary *w in (__bridge NSArray *)list) {
        if ([w[(id)kCGWindowLayer] intValue] != kCGPopUpMenuWindowLevel) continue;
        NSNumber *alpha = w[(id)kCGWindowAlpha];
        if (alpha && alpha.doubleValue <= 0.01) continue;
        CGRect bounds = CGRectZero;
        if (CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &bounds)) {
            if (bounds.size.width <= 1.0 || bounds.size.height <= 1.0) continue;
        }
        open = YES;
        break;
    }
    CFRelease(list);
    return open;
}

#pragma mark - Notch

- (void)scheduleNotchCheck {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf checkNotch];
    });
}

// Counts other apps' menu bar icons that sit behind the camera notch (or past it, over the app
// menus): with too many icons, macOS has nowhere to show them. Reads only window positions.
- (NSUInteger)countIconsBehindNotch {
    NSUInteger count = 0;
    NSArray<NSScreen *> *screens = [NSScreen screens];
    if (screens.count == 0) return 0;
    CGFloat primaryTop = NSMaxY(screens.firstObject.frame);
    for (NSScreen *screen in screens) {
        if (screen.safeAreaInsets.top <= 0) continue; // no notch on this display
        NSRect right = screen.auxiliaryTopRightArea;
        if (NSIsEmptyRect(right)) continue;
        // These rects may be relative to the display; make them global like window frames.
        if (screen.frame.origin.x != 0 && NSMaxX(right) <= screen.frame.size.width + 1) {
            right.origin.x += screen.frame.origin.x;
        }
        CGFloat usableLeft = NSMinX(right);
        CGFloat screenTopCG = primaryTop - NSMaxY(screen.frame);

        // On recent macOS every menu bar icon window belongs to Control Center, so our own
        // icons are recognized by position rather than by owner.
        NSMutableArray<NSValue *> *ours = [NSMutableArray array];
        for (NSStatusItem *item in @[_toggleItem, _separatorItem, _alwaysItem ?: _toggleItem]) {
            if (item.button.window) [ours addObject:[NSValue valueWithRect:item.button.window.frame]];
        }

        CFArrayRef list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
        if (!list) continue;
        for (NSDictionary *w in (__bridge NSArray *)list) {
            if ([w[(id)kCGWindowLayer] intValue] != kCGStatusWindowLevel) continue;
            if ([w[(id)kCGWindowOwnerPID] intValue] == getpid()) continue;
            CGRect b;
            if (!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &b)) continue;
            if (fabs(b.origin.y - screenTopCG) > 2.0) continue;          // not in this display's menu bar
            if (b.origin.x < NSMinX(screen.frame)) continue;             // pushed off screen on purpose
            BOOL isOurs = NO;
            for (NSValue *v in ours) {
                if (fabs(NSMinX(v.rectValue) - b.origin.x) < 1.0 && fabs(NSWidth(v.rectValue) - b.size.width) < 1.0) isOurs = YES;
            }
            if (isOurs) continue;
            if (b.origin.x < usableLeft) count++;
        }
        CFRelease(list);
    }
    return count;
}

- (void)checkNotch {
    if (_state == MenulineStateCollapsed) return;
    _iconsBehindNotch = [self countIconsBehindNotch];
    if (_iconsBehindNotch == 0) return;
    TBLog(@"[Menuline] %lu icon(s) don't fit next to the notch", (unsigned long)_iconsBehindNotch);
    if ([[NSUserDefaults standardUserDefaults] boolForKey:kNotchWarningSuppressedKey]) return;

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = L(@"Some icons are behind the notch");
    alert.informativeText = [NSString stringWithFormat:
        L(@"%lu menu bar icon(s) don't fit next to the camera notch, so macOS can't show them. Hide icons you rarely use (⌘-drag them left of the | line), or turn on the \"always hidden\" section in Settings."),
        (unsigned long)_iconsBehindNotch];
    [alert addButtonWithTitle:L(@"OK")];
    alert.showsSuppressionButton = YES;
    alert.suppressionButton.title = L(@"Don't show this again");
    [NSApp activateIgnoringOtherApps:YES];
    [alert runModal];
    if (alert.suppressionButton.state == NSControlStateValueOn) {
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:kNotchWarningSuppressedKey];
    }
}

#pragma mark - Hidden Bar

- (BOOL)hasOwnLayout {
    return [[NSUserDefaults standardUserDefaults] objectForKey:[kPositionKeyPrefix stringByAppendingString:kSeparatorName]] != nil;
}

- (NSUserDefaults *)hiddenBarDefaults {
    return [[NSUserDefaults alloc] initWithSuiteName:kHiddenBarDomain];
}

- (BOOL)hiddenBarLayoutAvailable {
    NSUserDefaults *hb = [self hiddenBarDefaults];
    return [hb objectForKey:[kPositionKeyPrefix stringByAppendingString:@"hiddenbar_separate"]] != nil &&
           [hb objectForKey:[kPositionKeyPrefix stringByAppendingString:@"hiddenbar_expandcollapse"]] != nil;
}

// Hidden Bar uses the same three-item design: arrow, separator and "always hidden" separator.
- (void)copyHiddenBarLayout {
    NSUserDefaults *hb = [self hiddenBarDefaults];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSDictionary<NSString *, NSString *> *map = @{
        @"hiddenbar_expandcollapse": kToggleName,
        @"hiddenbar_separate": kSeparatorName,
        @"hiddenbar_terminate": kAlwaysName,
    };
    for (NSString *theirs in map) {
        id pos = [hb objectForKey:[kPositionKeyPrefix stringByAppendingString:theirs]];
        if (pos) [d setObject:pos forKey:[kPositionKeyPrefix stringByAppendingString:map[theirs]]];
    }
    if ([hb objectForKey:@"alwaysHiddenSectionEnabled"]) {
        [d setBool:[hb boolForKey:@"alwaysHiddenSectionEnabled"] forKey:@"MenulineAlwaysHiddenEnabled"];
    }
    id seconds = [hb objectForKey:@"numberOfSecondForAutoHide"];
    if ([seconds isKindOfClass:[NSNumber class]]) {
        [d setInteger:[seconds integerValue] forKey:@"MenulineAutoCollapseSeconds"];
    }
    [d synchronize];
}

- (void)importFromHiddenBarAfterConfirming {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = L(@"Import the layout from Hidden Bar?");
    alert.informativeText = L(@"Menuline will put its arrow and lines where Hidden Bar had them, so the same icons stay hidden. Menuline restarts to apply it. Quit Hidden Bar so the two apps don't hide icons at the same time.");
    [alert addButtonWithTitle:L(@"Import and Restart")];
    [alert addButtonWithTitle:L(@"Cancel")];
    [NSApp activateIgnoringOtherApps:YES];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    // Remove our items first so their old positions aren't written back on quit.
    NSStatusBar *bar = [NSStatusBar systemStatusBar];
    [bar removeStatusItem:_toggleItem];
    [bar removeStatusItem:_separatorItem];
    if (_alwaysItem) [bar removeStatusItem:_alwaysItem];
    _toggleItem = nil;
    _separatorItem = nil;
    _alwaysItem = nil;
    [self copyHiddenBarLayout];
    [self relaunch];
}

- (void)relaunch {
    NSString *path = [NSBundle mainBundle].bundlePath;
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = @[@"-c", @"sleep 1; /usr/bin/open \"$0\"", path];
    [task launchAndReturnError:nil];
    [NSApp terminate:nil];
}

- (void)warnIfHiddenBarIsRunning {
    NSArray *running = [NSRunningApplication runningApplicationsWithBundleIdentifier:kHiddenBarDomain];
    if (running.count == 0) return;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = L(@"Hidden Bar is also running");
    alert.informativeText = L(@"Two icon hiders in one menu bar push each other's icons around. Quit Hidden Bar to use Menuline.");
    [alert addButtonWithTitle:L(@"Quit Hidden Bar")];
    [alert addButtonWithTitle:L(@"Keep Both")];
    [NSApp activateIgnoringOtherApps:YES];
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        for (NSRunningApplication *app in running) [app terminate];
    }
}

#pragma mark - Mouse

- (void)onToggleClicked:(NSStatusBarButton *)sender {
    NSEvent *ev = NSApp.currentEvent;
    BOOL wantsMenu = (ev.type == NSEventTypeRightMouseUp) ||
                     (ev.modifierFlags & NSEventModifierFlagControl);
    if (wantsMenu) {
        [self showMenuFromButton:sender];
        return;
    }
    [self stopHoverWatch];
    BOOL option = (ev.modifierFlags & NSEventModifierFlagOption) != 0;
    if (option && _alwaysItem) {
        [self setState:(_state == MenulineStateShowAll ? MenulineStateCollapsed : MenulineStateShowAll)];
    } else {
        [self setState:(_state == MenulineStateCollapsed ? MenulineStateExpanded : MenulineStateCollapsed)];
    }
}

- (void)showMenuFromButton:(NSStatusBarButton *)button {
    [self rebuildMenu];
    [_menu popUpMenuPositioningItem:nil
                         atLocation:NSMakePoint(0, NSHeight(button.bounds) + 4)
                             inView:button];
}

#pragma mark - Menu

- (NSMenuItem *)addItem:(NSString *)title action:(SEL)action {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:@""];
    item.target = self;
    [_menu addItem:item];
    return item;
}

- (void)addInfo:(NSString *)text {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:text action:nil keyEquivalent:@""];
    item.enabled = NO;
    [_menu addItem:item];
}

- (void)rebuildMenu {
    [_menu removeAllItems];

    NSString *version = [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"] ?: @"";
    [self addInfo:[NSString stringWithFormat:@"Menuline %@", version]];
    [self addInfo:L(@"Hold ⌘ and drag icons left of the | line to hide them")];

    if (![self isArrangementValid]) {
        [self addInfo:L(@"⚠️ The | line is right of the arrow: ⌘-drag it to the left")];
    }
    if (![self isAlwaysArrangementValid]) {
        [self addInfo:L(@"⚠️ The ‖ line must be left of the | line: ⌘-drag it to the left")];
    }
    if (_iconsBehindNotch > 0 && _state != MenulineStateCollapsed) {
        [self addInfo:[NSString stringWithFormat:L(@"⚠️ %lu icon(s) don't fit next to the notch"), (unsigned long)_iconsBehindNotch]];
    }

    [_menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *toggle = [self addItem:(_state == MenulineStateCollapsed ? L(@"Show Hidden Icons") : L(@"Hide Icons"))
                                action:@selector(menuToggle:)];
    NSInteger code = MenulinePrefs.hotkeyKeyCode;
    if (code >= 0) {
        toggle.title = [NSString stringWithFormat:@"%@   %@", toggle.title,
                        [HotkeyManager displayStringForKeyCode:(UInt32)code modifiers:MenulinePrefs.hotkeyModifiers]];
    }
    if (_alwaysItem && _state != MenulineStateShowAll) {
        [self addItem:L(@"Show All Icons (⌥-Click)") action:@selector(menuShowAll:)];
    }

    NSMenuItem *autoParent = [[NSMenuItem alloc] initWithTitle:L(@"Auto-Hide After") action:nil keyEquivalent:@""];
    NSMenu *autoMenu = [[NSMenu alloc] init];
    NSInteger cur = MenulinePrefs.autoCollapseSeconds;
    for (NSNumber *n in @[@0, @5, @10, @15, @30, @60]) {
        NSString *t = n.integerValue == 0 ? L(@"Never") : [NSString stringWithFormat:L(@"%ld seconds"), (long)n.integerValue];
        NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:t action:@selector(menuSetAutoCollapse:) keyEquivalent:@""];
        it.target = self;
        it.tag = n.integerValue;
        it.state = (cur == n.integerValue) ? NSControlStateValueOn : NSControlStateValueOff;
        [autoMenu addItem:it];
    }
    autoParent.submenu = autoMenu;
    [_menu addItem:autoParent];

    [self addItem:L(@"Show Icons on Hover") action:@selector(menuToggleHover:)].state = MenulinePrefs.showOnHover;
    [self addItem:L(@"\"Always Hidden\" Section") action:@selector(menuToggleAlwaysHidden:)].state = MenulinePrefs.alwaysHiddenEnabled;
    [self addItem:L(@"Launch at Login") action:@selector(menuToggleLaunchAtLogin:)].state =
        ([SMAppService mainAppService].status == SMAppServiceStatusEnabled);

    [_menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *settings = [self addItem:L(@"Settings…") action:@selector(menuSettings:)];
    settings.keyEquivalent = @",";
    if ([self hiddenBarLayoutAvailable]) {
        [self addItem:L(@"Import Layout from Hidden Bar…") action:@selector(menuImportHiddenBar:)];
    }
    [self addItem:L(@"Check for Updates…") action:@selector(menuCheckForUpdates:)];
    [self addItem:L(@"About Menuline") action:@selector(menuAbout:)];
    NSMenuItem *quit = [self addItem:L(@"Quit Menuline") action:@selector(menuQuit:)];
    quit.keyEquivalent = @"q";
}

- (void)menuToggle:(id)sender {
    [self stopHoverWatch];
    [self setState:(_state == MenulineStateCollapsed ? MenulineStateExpanded : MenulineStateCollapsed)];
}

- (void)menuShowAll:(id)sender {
    [self setState:MenulineStateShowAll];
}

- (void)menuSetAutoCollapse:(NSMenuItem *)sender {
    MenulinePrefs.autoCollapseSeconds = sender.tag;
}

- (void)menuToggleHover:(id)sender {
    MenulinePrefs.showOnHover = !MenulinePrefs.showOnHover;
}

- (void)menuToggleAlwaysHidden:(id)sender {
    MenulinePrefs.alwaysHiddenEnabled = !MenulinePrefs.alwaysHiddenEnabled;
    if (MenulinePrefs.alwaysHiddenEnabled) {
        // Show everything so the new ‖ line can be ⌘-dragged into place.
        [self setState:MenulineStateShowAll];
    }
}

- (void)menuToggleLaunchAtLogin:(id)sender {
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (svc.status == SMAppServiceStatusEnabled) {
        [svc unregisterAndReturnError:&err];
    } else {
        [svc registerAndReturnError:&err];
    }
    if (err) {
        TBLog(@"[Menuline] Changing the login item failed: %@", err);
        NSBeep();
    }
}

- (void)menuSettings:(id)sender {
    [[SettingsWindowController sharedController] showWindow:nil];
}

- (void)menuImportHiddenBar:(id)sender {
    [self importFromHiddenBarAfterConfirming];
}

- (void)menuCheckForUpdates:(id)sender {
    [_updateChecker checkNow];
}

- (void)menuAbout:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    [NSApp orderFrontStandardAboutPanelWithOptions:@{
        NSAboutPanelOptionCredits: [[NSAttributedString alloc] initWithString:L(@"Hide menu bar icons you don't need.\nFree and open source (MIT).\ngithub.com/tikacrazy/menuline")
                                                                   attributes:@{
            NSFontAttributeName: [NSFont systemFontOfSize:11],
            NSForegroundColorAttributeName: [NSColor secondaryLabelColor]
        }]
    }];
}

- (void)menuQuit:(id)sender {
    [NSApp terminate:nil];
}

@end

#import "AppDelegate.h"
#import <ServiceManagement/ServiceManagement.h>
#import <os/log.h>
#import "Localization.h"

// NSLog output is redacted as <private>; log publicly with os_log so `log show` can read it.
#define TBLog(fmt, ...) os_log(OS_LOG_DEFAULT, "%{public}s", [[NSString stringWithFormat:(fmt), ##__VA_ARGS__] UTF8String])

// How hiding works: two status items, an arrow (toggle) and a "|" separator to its left.
// To hide, the separator is stretched so every icon to its left is pushed off screen.
// Users ⌘-drag icons to the left of the separator to choose which ones get hidden.
// (Works on macOS 26 and earlier; a future macOS may ignore very long items and need another approach.)

static NSString * const kAutoCollapseKey = @"MenulineAutoCollapseSeconds";
static NSString * const kCollapseOnLaunchKey = @"MenulineCollapseOnLaunch";
static NSString * const kDidSetupLoginKey = @"MenulineDidSetupLoginItem";

static const CGFloat kExpandedLength = 20.0;
static const CGFloat kMaxStatusItemLength = 10000.0; // hard limit of NSStatusItem.length

@interface AppDelegate () <NSMenuDelegate> {
    NSStatusItem *_toggleItem;
    NSStatusItem *_separatorItem;
    NSTimer *_autoCollapseTimer;
    NSMenu *_menu;
    BOOL _collapsed;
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

    [[NSUserDefaults standardUserDefaults] registerDefaults:@{
        kAutoCollapseKey: @10,
        kCollapseOnLaunchKey: @YES,
    }];

    // Create the arrow first, then the separator: later items go to the left, so the separator starts in the right place.
    _toggleItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSVariableStatusItemLength];
    _toggleItem.autosaveName = @"menuline_toggle";
    _toggleItem.behavior = 0; // don't allow ⌘-dragging it out of the menu bar to remove it
    _toggleItem.button.target = self;
    _toggleItem.button.action = @selector(onToggleClicked:);
    [_toggleItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    _toggleItem.button.toolTip = L(@"Menuline: click to hide or show, right-click for the menu");

    _separatorItem = [[NSStatusBar systemStatusBar] statusItemWithLength:kExpandedLength];
    _separatorItem.autosaveName = @"menuline_separator";
    _separatorItem.behavior = 0;
    _separatorItem.button.image = [self separatorImage];
    _separatorItem.button.target = self;
    _separatorItem.button.action = @selector(onToggleClicked:);
    [_separatorItem.button sendActionOn:(NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp)];
    _separatorItem.button.toolTip = L(@"Hold ⌘ and drag icons left of this line to hide them");

    // Bring the items back if they were hidden (e.g. turned off in Settings)
    _toggleItem.visible = YES;
    _separatorItem.visible = YES;

    _menu = [[NSMenu alloc] init];
    _menu.delegate = self;

    // First launch: turn on launch at login (can be turned off in the right-click menu)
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

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(screensChanged:)
                                                 name:NSApplicationDidChangeScreenParametersNotification
                                               object:nil];

    [self setCollapsed:NO];

    if ([[NSUserDefaults standardUserDefaults] boolForKey:kCollapseOnLaunchKey]) {
        // Wait for the menu bar to lay out its icons before checking and hiding
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self setCollapsed:YES];
        });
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

// The separator must be left of the arrow, or stretching it would hide the arrow too.
- (BOOL)isArrangementValid {
    NSWindow *sepWin = _separatorItem.button.window;
    NSWindow *togWin = _toggleItem.button.window;
    if (!sepWin || !togWin) return NO;
    CGFloat sepX = NSMaxX(sepWin.frame);
    CGFloat togX = NSMinX(togWin.frame);
    if (sepX <= 0 || togX <= 0) return YES; // position not measurable yet; assume it's fine
    return sepX <= togX + 1.0;
}

- (void)setCollapsed:(BOOL)collapsed {
    [_autoCollapseTimer invalidate];
    _autoCollapseTimer = nil;

    if (collapsed && ![self isArrangementValid]) {
        TBLog(@"[Menuline] The | line is right of the arrow; not hiding so the arrow stays visible.");
        NSBeep();
        collapsed = NO;
    }

    _collapsed = collapsed;
    if (collapsed) {
        _separatorItem.length = [self collapsedLength];
        _separatorItem.button.image = nil;
    } else {
        _separatorItem.length = kExpandedLength;
        _separatorItem.button.image = [self separatorImage];
        [self scheduleAutoCollapse];
    }
    [self updateToggleIcon];

    dispatch_async(dispatch_get_main_queue(), ^{
        TBLog(@"[Menuline] %@: line x=%.0f..%.0f, arrow x=%.0f..%.0f",
              self->_collapsed ? @"hidden" : @"shown",
              NSMinX(self->_separatorItem.button.window.frame), NSMaxX(self->_separatorItem.button.window.frame),
              NSMinX(self->_toggleItem.button.window.frame), NSMaxX(self->_toggleItem.button.window.frame));
    });
}

- (void)scheduleAutoCollapse {
    NSInteger seconds = [[NSUserDefaults standardUserDefaults] integerForKey:kAutoCollapseKey];
    if (seconds <= 0) return;
    __weak typeof(self) weakSelf = self;
    _autoCollapseTimer = [NSTimer scheduledTimerWithTimeInterval:seconds repeats:NO block:^(NSTimer *t) {
        __strong typeof(weakSelf) self_ = weakSelf;
        if (!self_) return;
        // If a menu is open (mouse held), wait instead of hiding mid-interaction
        if ([NSEvent pressedMouseButtons] != 0) {
            [self_ scheduleAutoCollapse];
            return;
        }
        [self_ setCollapsed:YES];
    }];
}

- (void)updateToggleIcon {
    // Hidden: arrow points left (click to expand). Shown: points right (click to collapse).
    NSString *symbol = _collapsed ? @"chevron.left" : @"chevron.right";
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

- (void)screensChanged:(NSNotification *)note {
    if (_collapsed) {
        _separatorItem.length = [self collapsedLength];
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
    [self setCollapsed:!_collapsed];
}

- (void)showMenuFromButton:(NSStatusBarButton *)button {
    [self rebuildMenu];
    [_menu popUpMenuPositioningItem:nil
                         atLocation:NSMakePoint(0, NSHeight(button.bounds) + 4)
                             inView:button];
}

#pragma mark - Menu

- (void)rebuildMenu {
    [_menu removeAllItems];

    NSString *version = [NSBundle mainBundle].infoDictionary[@"CFBundleShortVersionString"] ?: @"";
    NSMenuItem *title = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"Menuline %@", version] action:nil keyEquivalent:@""];
    title.enabled = NO;
    [_menu addItem:title];

    NSMenuItem *hint = [[NSMenuItem alloc] initWithTitle:L(@"Hold ⌘ and drag icons left of the | line to hide them") action:nil keyEquivalent:@""];
    hint.enabled = NO;
    [_menu addItem:hint];

    if (![self isArrangementValid]) {
        NSMenuItem *warn = [[NSMenuItem alloc] initWithTitle:L(@"⚠️ The | line is right of the arrow: ⌘-drag it to the left") action:nil keyEquivalent:@""];
        warn.enabled = NO;
        [_menu addItem:warn];
    }

    [_menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *toggle = [[NSMenuItem alloc] initWithTitle:(_collapsed ? L(@"Show Hidden Icons") : L(@"Hide Icons"))
                                                    action:@selector(menuToggle:) keyEquivalent:@""];
    toggle.target = self;
    [_menu addItem:toggle];

    NSMenuItem *autoParent = [[NSMenuItem alloc] initWithTitle:L(@"Auto-Hide After") action:nil keyEquivalent:@""];
    NSMenu *autoMenu = [[NSMenu alloc] init];
    NSInteger cur = [[NSUserDefaults standardUserDefaults] integerForKey:kAutoCollapseKey];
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

    NSMenuItem *onLaunch = [[NSMenuItem alloc] initWithTitle:L(@"Hide Icons at Launch") action:@selector(menuToggleCollapseOnLaunch:) keyEquivalent:@""];
    onLaunch.target = self;
    onLaunch.state = [[NSUserDefaults standardUserDefaults] boolForKey:kCollapseOnLaunchKey] ? NSControlStateValueOn : NSControlStateValueOff;
    [_menu addItem:onLaunch];

    NSMenuItem *login = [[NSMenuItem alloc] initWithTitle:L(@"Launch at Login") action:@selector(menuToggleLaunchAtLogin:) keyEquivalent:@""];
    login.target = self;
    login.state = ([SMAppService mainAppService].status == SMAppServiceStatusEnabled) ? NSControlStateValueOn : NSControlStateValueOff;
    [_menu addItem:login];

    [_menu addItem:[NSMenuItem separatorItem]];

    NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:L(@"About Menuline") action:@selector(menuAbout:) keyEquivalent:@""];
    about.target = self;
    [_menu addItem:about];

    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:L(@"Quit Menuline") action:@selector(menuQuit:) keyEquivalent:@"q"];
    quit.target = self;
    [_menu addItem:quit];
}

- (void)menuToggle:(id)sender {
    [self setCollapsed:!_collapsed];
}

- (void)menuSetAutoCollapse:(NSMenuItem *)sender {
    [[NSUserDefaults standardUserDefaults] setInteger:sender.tag forKey:kAutoCollapseKey];
    if (!_collapsed) {
        [_autoCollapseTimer invalidate];
        _autoCollapseTimer = nil;
        [self scheduleAutoCollapse];
    }
}

- (void)menuToggleCollapseOnLaunch:(id)sender {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:![d boolForKey:kCollapseOnLaunchKey] forKey:kCollapseOnLaunchKey];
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
    // Restore the icons before quitting
    _separatorItem.length = kExpandedLength;
    [NSApp terminate:nil];
}

@end

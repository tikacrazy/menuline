#import "SettingsWindowController.h"
#import "MenulinePrefs.h"
#import "ShortcutRecorder.h"
#import "Localization.h"
#import <ServiceManagement/ServiceManagement.h>

@interface SettingsWindowController () <NSWindowDelegate>
@end

@implementation SettingsWindowController {
    NSButton *_launchAtLogin;
    NSButton *_collapseOnLaunch;
    NSButton *_checkUpdates;
    NSPopUpButton *_autoCollapse;
    NSButton *_showOnHover;
    NSButton *_alwaysHidden;
    ShortcutRecorder *_recorder;
    NSButton *_importButton;
}

static NSArray<NSNumber *> *AutoCollapseChoices(void) {
    return @[@0, @5, @10, @15, @30, @60];
}

+ (instancetype)sharedController {
    static SettingsWindowController *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[SettingsWindowController alloc] init]; });
    return instance;
}

- (instancetype)init {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 480, 500)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                                     backing:NSBackingStoreBuffered
                                                       defer:YES];
    window.title = L(@"Menuline Settings");
    window.releasedWhenClosed = NO;
    self = [super initWithWindow:window];
    if (self) {
        window.delegate = self;
        [self buildUI];
    }
    return self;
}

- (NSTextField *)sectionLabel:(NSString *)title {
    NSTextField *l = [NSTextField labelWithString:title];
    l.font = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
    return l;
}

- (NSTextField *)noteLabel:(NSString *)text {
    NSTextField *l = [NSTextField wrappingLabelWithString:text];
    l.font = [NSFont systemFontOfSize:11];
    l.textColor = [NSColor secondaryLabelColor];
    [l.widthAnchor constraintEqualToConstant:400].active = YES;
    return l;
}

- (NSView *)indented:(NSView *)view {
    NSStackView *row = [NSStackView stackViewWithViews:@[view]];
    row.edgeInsets = NSEdgeInsetsMake(0, 20, 0, 0);
    return row;
}

- (void)buildUI {
    _launchAtLogin = [NSButton checkboxWithTitle:L(@"Launch at login") target:self action:@selector(toggleLogin:)];
    _collapseOnLaunch = [NSButton checkboxWithTitle:L(@"Hide icons at launch") target:self action:@selector(toggleCollapseOnLaunch:)];
    _checkUpdates = [NSButton checkboxWithTitle:L(@"Check for updates automatically") target:self action:@selector(toggleUpdates:)];
    NSButton *checkNow = [NSButton buttonWithTitle:L(@"Check Now") target:self action:@selector(checkNow:)];
    checkNow.controlSize = NSControlSizeSmall;
    NSStackView *updatesRow = [NSStackView stackViewWithViews:@[_checkUpdates, checkNow]];

    _autoCollapse = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for (NSNumber *n in AutoCollapseChoices()) {
        [_autoCollapse addItemWithTitle:(n.integerValue == 0 ? L(@"Never")
                                         : [NSString stringWithFormat:L(@"%ld seconds"), (long)n.integerValue])];
    }
    _autoCollapse.target = self;
    _autoCollapse.action = @selector(changeAutoCollapse:);
    NSStackView *autoRow = [NSStackView stackViewWithViews:@[[NSTextField labelWithString:L(@"Hide the icons again after:")], _autoCollapse]];

    _showOnHover = [NSButton checkboxWithTitle:L(@"Show hidden icons when the pointer rests on the arrow") target:self action:@selector(toggleHover:)];
    _alwaysHidden = [NSButton checkboxWithTitle:L(@"Add an \"always hidden\" section") target:self action:@selector(toggleAlwaysHidden:)];
    NSTextField *alwaysNote = [self noteLabel:L(@"A second line appears left of the | line. Icons left of it stay hidden even when you show the others. ⌥-click the arrow to see them.")];

    _recorder = [[ShortcutRecorder alloc] initWithFrame:NSMakeRect(0, 0, 200, 28)];
    [_recorder.widthAnchor constraintEqualToConstant:200].active = YES;
    _recorder.onChange = ^(NSInteger code, NSEventModifierFlags mods) {
        [MenulinePrefs setHotkeyKeyCode:code modifiers:mods];
    };
    NSStackView *shortcutRow = [NSStackView stackViewWithViews:@[[NSTextField labelWithString:L(@"Hide or show icons:")], _recorder]];
    NSTextField *shortcutNote = [self noteLabel:L(@"Click the button, then press the keys. Press Delete to remove the shortcut.")];

    _importButton = [NSButton buttonWithTitle:L(@"Import Layout from Hidden Bar") target:self action:@selector(importHiddenBar:)];
    NSTextField *importNote = [self noteLabel:L(@"Copies where Hidden Bar's arrow and lines were, so the same icons stay hidden. Menuline restarts to apply it.")];

    NSArray<NSView *> *views = @[
        [self sectionLabel:L(@"General")], [self indented:_launchAtLogin], [self indented:_collapseOnLaunch], [self indented:updatesRow],
        [self sectionLabel:L(@"Hiding")], [self indented:autoRow], [self indented:_showOnHover], [self indented:_alwaysHidden], [self indented:alwaysNote],
        [self sectionLabel:L(@"Keyboard Shortcut")], [self indented:shortcutRow], [self indented:shortcutNote],
        [self sectionLabel:L(@"Switching from Hidden Bar")], [self indented:_importButton], [self indented:importNote],
    ];
    NSStackView *stack = [NSStackView stackViewWithViews:views];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 8;
    stack.edgeInsets = NSEdgeInsetsMake(20, 24, 24, 24);
    for (NSUInteger i = 1; i < views.count; i++) {
        if ([views[i] isKindOfClass:[NSTextField class]] && ((NSTextField *)views[i]).font.pointSize == 13) {
            [stack setCustomSpacing:18 afterView:views[i - 1]];
        }
    }
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    NSView *content = self.window.contentView;
    [content addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor],
    ]];
    [self.window setContentSize:stack.fittingSize];
}

- (void)refresh {
    _launchAtLogin.state = [SMAppService mainAppService].status == SMAppServiceStatusEnabled;
    _collapseOnLaunch.state = MenulinePrefs.collapseOnLaunch;
    _checkUpdates.state = MenulinePrefs.checkForUpdatesAutomatically;
    NSUInteger idx = [AutoCollapseChoices() indexOfObject:@(MenulinePrefs.autoCollapseSeconds)];
    [_autoCollapse selectItemAtIndex:(idx == NSNotFound ? 2 : idx)];
    _showOnHover.state = MenulinePrefs.showOnHover;
    _alwaysHidden.state = MenulinePrefs.alwaysHiddenEnabled;
    _recorder.keyCode = MenulinePrefs.hotkeyKeyCode;
    _recorder.modifiers = MenulinePrefs.hotkeyModifiers;
    _importButton.enabled = self.canImportFromHiddenBar ? self.canImportFromHiddenBar() : NO;
}

- (void)showWindow:(id)sender {
    [self refresh];
    if (!self.window.isVisible) [self.window center];
    [NSApp activateIgnoringOtherApps:YES];
    [super showWindow:sender];
    [self.window makeKeyAndOrderFront:nil];
}

- (void)windowDidBecomeKey:(NSNotification *)notification { [self refresh]; }

- (void)toggleLogin:(NSButton *)sender {
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (sender.state == NSControlStateValueOn) [svc registerAndReturnError:&err];
    else [svc unregisterAndReturnError:&err];
    if (err) NSBeep();
    [self refresh];
}

- (void)toggleCollapseOnLaunch:(NSButton *)sender { MenulinePrefs.collapseOnLaunch = sender.state == NSControlStateValueOn; }
- (void)toggleUpdates:(NSButton *)sender { MenulinePrefs.checkForUpdatesAutomatically = sender.state == NSControlStateValueOn; }
- (void)checkNow:(id)sender { if (self.onCheckForUpdates) self.onCheckForUpdates(); }
- (void)changeAutoCollapse:(NSPopUpButton *)sender {
    MenulinePrefs.autoCollapseSeconds = AutoCollapseChoices()[sender.indexOfSelectedItem].integerValue;
}
- (void)toggleHover:(NSButton *)sender { MenulinePrefs.showOnHover = sender.state == NSControlStateValueOn; }
- (void)toggleAlwaysHidden:(NSButton *)sender { MenulinePrefs.alwaysHiddenEnabled = sender.state == NSControlStateValueOn; }
- (void)importHiddenBar:(id)sender { if (self.onImportFromHiddenBar) self.onImportFromHiddenBar(); }

@end

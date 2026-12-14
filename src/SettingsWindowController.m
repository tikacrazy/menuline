#import "SettingsWindowController.h"
#import "MenulinePrefs.h"
#import "ShortcutRecorder.h"
#import "Localization.h"
#import "SettingsKit.h"
#import "AppLanguage.h"
#import <ServiceManagement/ServiceManagement.h>

@interface SettingsWindowController () <NSWindowDelegate>
@end

@implementation SettingsWindowController {
    NSSwitch *_launchAtLogin;
    NSSwitch *_collapseOnLaunch;
    NSSwitch *_checkUpdates;
    NSPopUpButton *_autoCollapse;
    NSSwitch *_showOnHover;
    NSSwitch *_alwaysHidden;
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
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 540, 500)
                                                   styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView
                                                     backing:NSBackingStoreBuffered
                                                       defer:YES];
    window.title = L(@"Menuline Settings");
    window.titlebarAppearsTransparent = YES;
    window.titleVisibility = NSWindowTitleHidden;
    window.movableByWindowBackground = YES;
    window.releasedWhenClosed = NO;
    self = [super initWithWindow:window];
    if (self) {
        window.delegate = self;
        [self buildUI];
    }
    return self;
}

- (void)buildUI {
    NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";

    _launchAtLogin = [SettingsKit switchWithTarget:self action:@selector(toggleLogin:)];
    _collapseOnLaunch = [SettingsKit switchWithTarget:self action:@selector(toggleCollapseOnLaunch:)];
    _checkUpdates = [SettingsKit switchWithTarget:self action:@selector(toggleUpdates:)];
    NSButton *checkNow = [NSButton buttonWithTitle:L(@"Check Now") target:self action:@selector(checkNow:)];

    _autoCollapse = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    for (NSNumber *n in AutoCollapseChoices()) {
        [_autoCollapse addItemWithTitle:(n.integerValue == 0 ? L(@"Never")
                                         : [NSString stringWithFormat:L(@"%ld seconds"), (long)n.integerValue])];
    }
    _autoCollapse.target = self;
    _autoCollapse.action = @selector(changeAutoCollapse:);

    _showOnHover = [SettingsKit switchWithTarget:self action:@selector(toggleHover:)];
    _alwaysHidden = [SettingsKit switchWithTarget:self action:@selector(toggleAlwaysHidden:)];

    _recorder = [[ShortcutRecorder alloc] initWithFrame:NSMakeRect(0, 0, 180, 28)];
    [_recorder.widthAnchor constraintEqualToConstant:180].active = YES;
    _recorder.onChange = ^(NSInteger code, NSEventModifierFlags mods) {
        [MenulinePrefs setHotkeyKeyCode:code modifiers:mods];
    };

    _importButton = [NSButton buttonWithTitle:L(@"Import and Restart") target:self action:@selector(importHiddenBar:)];

    NSArray<NSView *> *views = @[
        [SettingsKit headerWithTitle:@"Menuline" subtitle:L(@"Hide the menu bar icons you don't need")],

        [SettingsKit sectionTitle:L(@"General") symbol:@"gearshape.fill" color:[NSColor systemGrayColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Language") subtitle:nil control:[AppLanguage popUpButton]],
            [SettingsKit rowWithTitle:L(@"Launch at login") subtitle:nil control:_launchAtLogin],
            [SettingsKit rowWithTitle:L(@"Check for updates automatically") subtitle:nil control:_checkUpdates],
            [SettingsKit rowWithTitle:[NSString stringWithFormat:L(@"Version %@"), version] subtitle:nil control:checkNow],
        ]],

        [SettingsKit sectionTitle:L(@"Hiding") symbol:@"eye.slash.fill" color:[NSColor systemBlueColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Hide icons at launch") subtitle:nil control:_collapseOnLaunch],
            [SettingsKit rowWithTitle:L(@"Auto-Hide After") subtitle:nil control:_autoCollapse],
            [SettingsKit rowWithTitle:L(@"Show hidden icons when the pointer rests on the arrow") subtitle:nil control:_showOnHover],
            [SettingsKit rowWithTitle:L(@"Add an \"always hidden\" section")
                             subtitle:L(@"A second line appears left of the | line. Icons left of it stay hidden even when you show the others. ⌥-click the arrow to see them.")
                              control:_alwaysHidden],
        ]],

        [SettingsKit sectionTitle:L(@"Keyboard Shortcut") symbol:@"keyboard.fill" color:[NSColor systemPurpleColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Shortcut to hide or show icons")
                             subtitle:L(@"Click the button, then press the keys. Press Delete to remove the shortcut.")
                              control:_recorder],
        ]],

        [SettingsKit sectionTitle:L(@"Switching from Hidden Bar") symbol:@"arrow.left.arrow.right" color:[NSColor systemOrangeColor]],
        [SettingsKit cardWithRows:@[
            [SettingsKit rowWithTitle:L(@"Import Layout from Hidden Bar")
                             subtitle:L(@"Copies where Hidden Bar's arrow and lines were, so the same icons stay hidden. Menuline restarts to apply it.")
                              control:_importButton],
        ]],
    ];
    [SettingsKit installForm:[SettingsKit formWithViews:views width:540] inWindow:self.window];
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

- (void)toggleLogin:(NSSwitch *)sender {
    SMAppService *svc = [SMAppService mainAppService];
    NSError *err = nil;
    if (sender.state == NSControlStateValueOn) [svc registerAndReturnError:&err];
    else [svc unregisterAndReturnError:&err];
    if (err) NSBeep();
    [self refresh];
}

- (void)toggleCollapseOnLaunch:(NSSwitch *)sender { MenulinePrefs.collapseOnLaunch = sender.state == NSControlStateValueOn; }
- (void)toggleUpdates:(NSSwitch *)sender { MenulinePrefs.checkForUpdatesAutomatically = sender.state == NSControlStateValueOn; }
- (void)checkNow:(id)sender { if (self.onCheckForUpdates) self.onCheckForUpdates(); }
- (void)changeAutoCollapse:(NSPopUpButton *)sender {
    MenulinePrefs.autoCollapseSeconds = AutoCollapseChoices()[sender.indexOfSelectedItem].integerValue;
}
- (void)toggleHover:(NSSwitch *)sender { MenulinePrefs.showOnHover = sender.state == NSControlStateValueOn; }
- (void)toggleAlwaysHidden:(NSSwitch *)sender { MenulinePrefs.alwaysHiddenEnabled = sender.state == NSControlStateValueOn; }
- (void)importHiddenBar:(id)sender { if (self.onImportFromHiddenBar) self.onImportFromHiddenBar(); }

@end

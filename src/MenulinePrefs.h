#import <Cocoa/Cocoa.h>

extern NSString * const MenulinePrefsDidChangeNotification;

/// User settings, stored in NSUserDefaults.
@interface MenulinePrefs : NSObject

/// Hide the icons again this many seconds after showing them (0 = never).
@property (class, nonatomic) NSInteger autoCollapseSeconds;
@property (class, nonatomic) BOOL collapseOnLaunch;
/// Show the hidden icons while the pointer rests on the arrow.
@property (class, nonatomic) BOOL showOnHover;
/// A second "always hidden" section, left of the | line, that only ⌥-click reveals.
@property (class, nonatomic) BOOL alwaysHiddenEnabled;
@property (class, nonatomic) BOOL checkForUpdatesAutomatically;

/// Global shortcut that hides or shows the icons. keyCode -1 means no shortcut.
@property (class, nonatomic, readonly) NSInteger hotkeyKeyCode;
@property (class, nonatomic, readonly) NSEventModifierFlags hotkeyModifiers;
+ (void)setHotkeyKeyCode:(NSInteger)keyCode modifiers:(NSEventModifierFlags)modifiers;

@end

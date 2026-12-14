#import "MenulinePrefs.h"
#import <Carbon/Carbon.h>

NSString * const MenulinePrefsDidChangeNotification = @"MenulinePrefsDidChangeNotification";

static NSString * const kAutoCollapseKey = @"MenulineAutoCollapseSeconds";
static NSString * const kCollapseOnLaunchKey = @"MenulineCollapseOnLaunch";
static NSString * const kShowOnHoverKey = @"MenulineShowOnHover";
static NSString * const kAlwaysHiddenKey = @"MenulineAlwaysHiddenEnabled";
static NSString * const kUpdatesKey = @"MenulineCheckForUpdates";
static NSString * const kHotkeyCodeKey = @"MenulineHotkeyKeyCode";
static NSString * const kHotkeyModsKey = @"MenulineHotkeyModifiers";

@implementation MenulinePrefs

+ (void)initialize {
    if (self != [MenulinePrefs class]) return;
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{
        kAutoCollapseKey: @10,
        kCollapseOnLaunchKey: @YES,
        kShowOnHoverKey: @NO,
        kAlwaysHiddenKey: @NO,
        kUpdatesKey: @YES,
        // ⌃⌥M by default
        kHotkeyCodeKey: @(kVK_ANSI_M),
        kHotkeyModsKey: @(NSEventModifierFlagControl | NSEventModifierFlagOption),
    }];
}

+ (void)changed {
    [[NSNotificationCenter defaultCenter] postNotificationName:MenulinePrefsDidChangeNotification object:nil];
}

+ (NSUserDefaults *)d { return [NSUserDefaults standardUserDefaults]; }

+ (NSInteger)autoCollapseSeconds { return [self.d integerForKey:kAutoCollapseKey]; }
+ (void)setAutoCollapseSeconds:(NSInteger)v { [self.d setInteger:v forKey:kAutoCollapseKey]; [self changed]; }
+ (BOOL)collapseOnLaunch { return [self.d boolForKey:kCollapseOnLaunchKey]; }
+ (void)setCollapseOnLaunch:(BOOL)v { [self.d setBool:v forKey:kCollapseOnLaunchKey]; [self changed]; }
+ (BOOL)showOnHover { return [self.d boolForKey:kShowOnHoverKey]; }
+ (void)setShowOnHover:(BOOL)v { [self.d setBool:v forKey:kShowOnHoverKey]; [self changed]; }
+ (BOOL)alwaysHiddenEnabled { return [self.d boolForKey:kAlwaysHiddenKey]; }
+ (void)setAlwaysHiddenEnabled:(BOOL)v { [self.d setBool:v forKey:kAlwaysHiddenKey]; [self changed]; }
+ (BOOL)checkForUpdatesAutomatically { return [self.d boolForKey:kUpdatesKey]; }
+ (void)setCheckForUpdatesAutomatically:(BOOL)v { [self.d setBool:v forKey:kUpdatesKey]; [self changed]; }

+ (NSInteger)hotkeyKeyCode { return [self.d integerForKey:kHotkeyCodeKey]; }
+ (NSEventModifierFlags)hotkeyModifiers { return (NSEventModifierFlags)[self.d integerForKey:kHotkeyModsKey]; }
+ (void)setHotkeyKeyCode:(NSInteger)keyCode modifiers:(NSEventModifierFlags)modifiers {
    [self.d setInteger:keyCode forKey:kHotkeyCodeKey];
    [self.d setInteger:(NSInteger)modifiers forKey:kHotkeyModsKey];
    [self changed];
}

@end

#import <Cocoa/Cocoa.h>

/// The Menuline Settings window.
@interface SettingsWindowController : NSWindowController

+ (instancetype)sharedController;

@property (nonatomic, copy) void (^onCheckForUpdates)(void);
@property (nonatomic, copy) void (^onImportFromHiddenBar)(void);
@property (nonatomic, copy) BOOL (^canImportFromHiddenBar)(void);

- (void)refresh;
@end

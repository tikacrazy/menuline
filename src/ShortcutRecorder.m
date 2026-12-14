#import "ShortcutRecorder.h"
#import "HotkeyManager.h"
#import "Localization.h"
#import <Carbon/Carbon.h>

@implementation ShortcutRecorder {
    BOOL _recording;
    id _monitor;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.bezelStyle = NSBezelStyleRounded;
        self.target = self;
        self.action = @selector(startRecording:);
        _keyCode = -1;
        [self updateTitle];
    }
    return self;
}

- (void)setKeyCode:(NSInteger)keyCode { _keyCode = keyCode; [self updateTitle]; }
- (void)setModifiers:(NSEventModifierFlags)modifiers { _modifiers = modifiers; [self updateTitle]; }

- (void)updateTitle {
    if (_recording) {
        self.title = L(@"Type a shortcut…");
    } else if (_keyCode < 0) {
        self.title = L(@"None — click to record");
    } else {
        self.title = [HotkeyManager displayStringForKeyCode:(UInt32)_keyCode modifiers:_modifiers];
    }
}

- (void)startRecording:(id)sender {
    if (_recording) {
        [self stopRecording];
        return;
    }
    _recording = YES;
    [self updateTitle];
    __weak typeof(self) weakSelf = self;
    _monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event) {
        return [weakSelf handleKey:event] ? nil : event;
    }];
}

- (void)stopRecording {
    _recording = NO;
    if (_monitor) [NSEvent removeMonitor:_monitor];
    _monitor = nil;
    [self updateTitle];
}

- (BOOL)handleKey:(NSEvent *)event {
    if (!_recording) return NO;
    NSEventModifierFlags mods = event.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagOption |
                                                       NSEventModifierFlagControl | NSEventModifierFlagShift);
    if (event.keyCode == kVK_Escape && mods == 0) {
        [self stopRecording];
        return YES;
    }
    if ((event.keyCode == kVK_Delete || event.keyCode == kVK_ForwardDelete) && mods == 0) {
        _keyCode = -1;
        _modifiers = 0;
        [self stopRecording];
        if (self.onChange) self.onChange(-1, 0);
        return YES;
    }
    // Require ⌘, ⌥ or ⌃ so the shortcut never swallows normal typing.
    if ((mods & (NSEventModifierFlagCommand | NSEventModifierFlagOption | NSEventModifierFlagControl)) == 0) {
        NSBeep();
        return YES;
    }
    _keyCode = event.keyCode;
    _modifiers = mods;
    [self stopRecording];
    if (self.onChange) self.onChange(_keyCode, _modifiers);
    return YES;
}

@end

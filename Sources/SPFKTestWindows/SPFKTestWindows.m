// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

#import "SPFKTestWindows.h"

#import <TargetConditionals.h>

#if TARGET_OS_OSX

#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static BOOL hidden = NO;

BOOL SPFKTestWindowsHidden(void) {
    return hidden;
}

// Orders every window of a package test process in at alpha 0, so tests run without windows
// appearing on screen. Set SPFK_SHOW_TEST_WINDOWS=1 (TEST_RUNNER_SPFK_SHOW_TEST_WINDOWS=1 through
// xcodebuild) to see them. Tests hosted in an app are left alone.
static BOOL ShouldHide(void) {
    NSDictionary<NSString *, NSString *> *environment = NSProcessInfo.processInfo.environment;

    if (environment[@"XCTestConfigurationFilePath"] == nil) { return NO; }
    if ([environment[@"SPFK_SHOW_TEST_WINDOWS"] isEqualToString:@"1"]) { return NO; }
    if ([NSBundle.mainBundle.bundlePath.pathExtension isEqualToString:@"app"]) { return NO; }

    return YES;
}

static void Exchange(SEL original, SEL replacement) {
    Method originalMethod = class_getInstanceMethod(NSWindow.class, original);
    Method replacementMethod = class_getInstanceMethod(NSWindow.class, replacement);

    if (originalMethod == NULL || replacementMethod == NULL) { return; }

    method_exchangeImplementations(originalMethod, replacementMethod);
}

@implementation NSWindow (SPFKTestWindows)

+ (void)load {
    if (!ShouldHide()) { return; }

    Exchange(@selector(orderWindow:relativeTo:), @selector(spfkTestWindows_orderWindow:relativeTo:));
    Exchange(@selector(orderFrontRegardless), @selector(spfkTestWindows_orderFrontRegardless));
    hidden = YES;
}

- (void)spfkTestWindows_orderWindow:(NSWindowOrderingMode)place relativeTo:(NSInteger)otherWindow {
    if (place != NSWindowOut) { self.alphaValue = 0; }

    [self spfkTestWindows_orderWindow:place relativeTo:otherWindow];
}

- (void)spfkTestWindows_orderFrontRegardless {
    self.alphaValue = 0;

    [self spfkTestWindows_orderFrontRegardless];
}

@end

#else

BOOL SPFKTestWindowsHidden(void) {
    return NO;
}

#endif

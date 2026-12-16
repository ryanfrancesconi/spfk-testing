// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

#if os(macOS)
    import AppKit
    import Foundation
    import Testing

    @MainActor
    @Suite(.disabled(if: ProcessInfo.processInfo.environment["SPFK_SHOW_TEST_WINDOWS"] == "1"))
    struct TestWindowsTests {
        private func makeWindow(styleMask: NSWindow.StyleMask = [.titled]) -> NSWindow {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                styleMask: styleMask,
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            return window
        }

        @Test func makeKeyAndOrderFrontOrdersInAtAlphaZero() {
            let window = makeWindow()
            defer { window.orderOut(nil) }

            window.makeKeyAndOrderFront(nil)

            #expect(window.isVisible)
            #expect(window.alphaValue == 0)
        }

        @Test func orderFrontRegardlessOrdersInAtAlphaZero() {
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                styleMask: [.titled, .utilityWindow],
                backing: .buffered,
                defer: false
            )
            panel.isReleasedWhenClosed = false
            defer { panel.orderOut(nil) }

            panel.orderFrontRegardless()

            #expect(panel.isVisible)
            #expect(panel.alphaValue == 0)
        }

        @Test func orderingOutLeavesAlphaAlone() {
            let window = makeWindow()
            window.alphaValue = 0.5

            window.orderOut(nil)

            #expect(!window.isVisible)
            #expect(window.alphaValue == 0.5)
        }
    }
#endif

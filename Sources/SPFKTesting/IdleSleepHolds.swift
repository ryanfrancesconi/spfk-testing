// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

#if os(macOS)
    import Foundation
    import IOKit.pwr_mgt

    /// How many holds on idle sleep named `reason` the system lists for this process.
    public func idleSleepHolds(reason: String) -> Int {
        var byProcess: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&byProcess) == kIOReturnSuccess,
              let all = byProcess?.takeRetainedValue() as? [Int: [[String: Any]]]
        else { return 0 }

        return (all[Int(getpid())] ?? []).count { $0[kIOPMAssertionNameKey] as? String == reason }
    }
#endif

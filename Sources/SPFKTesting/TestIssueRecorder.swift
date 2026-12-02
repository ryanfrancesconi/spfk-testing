// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation
import Testing

/// Records an issue on the current test for code that cannot import Testing, such as a library
/// linked into an app.
///
/// Such code finds this class at run time by its Objective-C name, `SPFKTestIssueRecorder`, and
/// sends it `recordIssue:`. It is present in any test process that links SPFKTesting, and absent
/// from a shipping app.
@objc(SPFKTestIssueRecorder)
public final class TestIssueRecorder: NSObject {
    @objc(recordIssue:)
    public static func recordIssue(_ comment: String) {
        Issue.record(Comment(rawValue: comment))
    }
}

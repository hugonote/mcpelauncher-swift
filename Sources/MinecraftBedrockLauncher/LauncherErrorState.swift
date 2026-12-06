import Foundation

struct LauncherErrorState: Equatable {
    var activeIssue: LauncherIssue?
    var errorText: String?
    var isBlockingNetworkUnavailable = false
}

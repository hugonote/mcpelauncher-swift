import Foundation

enum GooglePlayEndpoints {
    static let authURL = URL(string: "https://android.clients.google.com/auth")!
    static let checkinURL = URL(string: "https://android.clients.google.com/checkin")!
    static let userSettingsURL = URL(string: "https://android.clients.google.com/fdfe/userSettings")!
    static let tocURL = URL(string: "https://android.clients.google.com/fdfe/toc")!
    static let uploadDeviceConfigURL = URL(string: "https://android.clients.google.com/fdfe/uploadDeviceConfig")!
    static let acceptTosURL = URL(string: "https://android.clients.google.com/fdfe/acceptTos")!
    static let detailsURL = URL(string: "https://android.clients.google.com/fdfe/details")!
    static let bulkDetailsURL = URL(string: "https://android.clients.google.com/fdfe/bulkDetails")!
    static let deliveryURL = URL(string: "https://android.clients.google.com/fdfe/delivery")!
}

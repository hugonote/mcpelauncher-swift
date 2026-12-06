import Foundation

public enum GooglePlayError: Error, Sendable, Equatable {
    case invalidAuthResponse(String)
    case httpStatus(code: Int, body: String?)
    case noEntitlement(packageName: String)
    case unavailable(packageName: String, message: String)
    case versionCodeMissing(String)
    case invalidResponse(String)
}

extension GooglePlayError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidAuthResponse(let message):
            return "Invalid Google auth response: \(message)"
        case .httpStatus(let code, let body):
            if let body, !body.isEmpty {
                return "HTTP \(code): \(body)"
            }
            return "HTTP \(code)"
        case .noEntitlement(let packageName):
            return "No download entitlement for \(packageName)."
        case .unavailable(let packageName, let message):
            return "\(packageName) is unavailable: \(message)"
        case .versionCodeMissing(let message):
            return "Google Play response did not contain an app version code: \(message)"
        case .invalidResponse(let message):
            return "Invalid Google Play response: \(message)"
        }
    }
}

extension GooglePlayError {
    public var isServerRetrievalFailure: Bool {
        localizedDescription.localizedCaseInsensitiveContains("DF-DFERH-01")
    }

    static func throwIfNeeded(_ response: GooglePlayHTTPResponse, packageName: String? = nil) throws {
        guard !(200..<300).contains(response.statusCode) else {
            return
        }

        if let packageName,
           let body = response.utf8Body,
           let entitlement = entitlementError(in: body, packageName: packageName) {
            throw entitlement
        }

        throw GooglePlayError.httpStatus(code: response.statusCode, body: response.errorMessage)
    }

    static func entitlementError(in body: String, packageName: String) -> GooglePlayError? {
        let phrases = ["not owned", "not purchased", "no entitlement", "not entitled"]
        if phrases.contains(where: { body.range(of: $0, options: .caseInsensitive) != nil }) {
            return .noEntitlement(packageName: packageName)
        }
        return nil
    }
}

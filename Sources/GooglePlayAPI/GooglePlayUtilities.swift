import Foundation
import SwiftProtobuf

enum GooglePlayHeaders {
    static func authUserAgent(device: GooglePlayDeviceState) -> String {
        "GoogleAuth/1.4 (\(device.product) \(device.buildID)); gzip"
    }

    static func checkinUserAgent(device: GooglePlayDeviceState) -> String {
        "Dalvik/2.1.0 (Linux; U; Android \(device.buildVersionRelease); \(device.model) Build/\(device.buildID))"
    }

    static func dfeUserAgent(device: GooglePlayDeviceState) -> String {
        let abis = device.supportedABIs
        return "Android-Finsky/\(device.vendingVersionString) (api=3,versionCode=\(device.vendingVersion),sdk=\(device.sdkVersion),device=\(device.device),hardware=\(device.product),product=\(device.product),platformVersionRelease=\(device.buildVersionRelease),buildId=\(device.buildID),isWideScreen=0,supportedAbis=\(abis.joined(separator: ";")))"
    }

    static func downloadUserAgent(device: GooglePlayDeviceState) -> String {
        "AndroidDownloadManager/\(device.buildVersionRelease) (Linux; U; Android \(device.buildVersionRelease); \(device.model) Build/\(device.buildID))"
    }

    static func authHeaders(device: GooglePlayDeviceState, app: String) -> [String: String] {
        var headers = [
            "Content-Type": "application/x-www-form-urlencoded",
            "Accept": "*/*",
            "User-Agent": authUserAgent(device: device),
            "app": app
        ]
        if device.androidID != 0 {
            headers["device"] = device.androidIDHex
        }
        return headers
    }

    static func dfeHeaders(
        credential: GooglePlayCredential,
        includeDeviceConfigToken: Bool = false
    ) -> [String: String] {
        let locale = credential.device.locale.replacingOccurrences(of: "_", with: "-")
        var headers = [
            "Authorization": "GoogleLogin auth=\(credential.authCookie)",
            "User-Agent": dfeUserAgent(device: credential.device),
            "Accept-Language": locale,
            "Accept": "application/x-protobuf",
            "X-DFE-Device-Id": credential.device.androidIDHex,
            "X-DFE-Client-Id": "am-android-google",
            "X-DFE-Network-Type": "4",
            "X-DFE-Request-Params": "timeoutMs=2500",
            "X-DFE-Content-Filters": ""
        ]
        if let consistencyToken = credential.device.dfeConsistencyToken {
            headers["X-DFE-Device-Checkin-Consistency-Token"] = consistencyToken
        }
        if let tocCookie = credential.device.dfeTocCookie, !tocCookie.isEmpty {
            headers["X-DFE-Cookie"] = tocCookie
        }
        if includeDeviceConfigToken,
           let deviceConfigToken = credential.device.dfeDeviceConfigToken,
           !deviceConfigToken.isEmpty {
            headers["X-DFE-Device-Config-Token"] = deviceConfigToken
        }
        return headers
    }
}

extension GooglePlayHTTPRequest {
    static func delivery(packageName: String, versionCode: Int?, credential: GooglePlayCredential) -> GooglePlayHTTPRequest {
        GooglePlayHTTPRequest(
            method: .get,
            url: GooglePlayEndpoints.deliveryURL.appending(queryItems: [
                URLQueryItem(name: "doc", value: packageName),
                versionCode.map { URLQueryItem(name: "vc", value: String($0)) },
                URLQueryItem(name: "ot", value: "1"),
                URLQueryItem(name: "fdcf", value: "1"),
                URLQueryItem(name: "fdcf", value: "2")
            ].compactMap { $0 }),
            headers: GooglePlayHeaders.dfeHeaders(credential: credential)
        )
    }

    static func protobufPost(_ url: URL, body: Data, credential: GooglePlayCredential) -> GooglePlayHTTPRequest {
        var headers = GooglePlayHeaders.dfeHeaders(credential: credential, includeDeviceConfigToken: true)
        headers["Content-Type"] = "application/x-protobuf"
        return GooglePlayHTTPRequest(method: .post, url: url, headers: headers, body: body)
    }
}

enum GooglePlayForm {
    static func encode(_ pairs: [(String, String?)]) -> Data {
        let encoded = pairs.compactMap { key, value -> String? in
            guard let value else {
                return nil
            }
            return "\(escape(key))=\(escape(value))"
        }
        return Data(encoded.joined(separator: "&").utf8)
    }

    private static func escape(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
        return encoded.replacingOccurrences(of: "%20", with: "+")
    }
}

enum GooglePlayKeyValue {
    static func parse(data: Data) -> [String: String] {
        guard let text = String(data: data, encoding: .utf8) else {
            return [:]
        }
        return text
            .split(whereSeparator: \.isNewline)
            .reduce(into: [String: String]()) { fields, line in
                guard let separator = line.firstIndex(of: "=") else {
                    return
                }
                let key = String(line[..<separator])
                let valueStart = line.index(after: separator)
                fields[key] = String(line[valueStart..<line.endIndex])
            }
    }
}

extension String {
    var googlePlaySafeFileComponent: String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let scalars = unicodeScalars.map { scalar in
            allowed.contains(scalar) ? Character(scalar) : "_"
        }
        let safe = String(scalars)
        return safe.isEmpty ? "value" : safe
    }
}

extension SwiftProtobuf.Message {
    init(googlePlayBody body: Data) throws {
        do {
            try self.init(serializedBytes: body.googlePlayDecompressedIfGzipped())
        } catch {
            throw GooglePlayError.invalidResponse("Google Play sent an answer that could not be read (\(body.count) bytes).")
        }
    }
}

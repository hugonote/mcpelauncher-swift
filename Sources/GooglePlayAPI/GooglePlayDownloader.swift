import CryptoKit
import Foundation

struct GooglePlayDownloader: Sendable {
    private let transport: any GooglePlayHTTPTransport

    init(transport: any GooglePlayHTTPTransport) {
        self.transport = transport
    }

    func download(
        packageName: String,
        versionCode: Int,
        files: [GooglePlayDeliveryFile],
        outputDirectory: URL,
        device: GooglePlayDeviceState,
        progress: @Sendable @escaping (GooglePlayDownloadProgress) -> Void
    ) async throws -> [GooglePlayAPK] {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let knownTotalExpected = files.allSatisfy { $0.sizeBytes != nil }
            ? files.reduce(Int64(0)) { $0 + ($1.sizeBytes ?? 0) }
            : nil

        var completedBytes: Int64 = 0
        var apks: [GooglePlayAPK] = []
        let progressMetrics = GooglePlayDownloadProgressMetrics()
        var unnamedSplitCount = 0

        for file in files {
            let fileName = file.outputFileName(
                packageName: packageName,
                versionCode: versionCode,
                unnamedSplitIndex: unnamedSplitCount
            )
            if file.needsUnnamedSplitIndex {
                unnamedSplitCount += 1
            }
            let outputURL = outputDirectory.appendingPathComponent(fileName, isDirectory: false)
            let completedBeforeFile = completedBytes
            let report: @Sendable (Int64, Int64?) -> Void = { received, totalExpected in
                progress(progressMetrics.annotate(GooglePlayDownloadProgress(
                    totalBytesReceived: completedBeforeFile + received,
                    totalBytesExpected: totalExpected
                )))
            }

            var fileSize = file.sizeBytes.flatMap { size in
                (try? FileManager.default.googlePlayFileSize(at: outputURL)) == size
                    && (try? file.matchesSHA256(ofFileAt: outputURL)) == true ? size : nil
            }
            if fileSize == nil {
                let temporaryURL = outputDirectory.appendingPathComponent(
                    ".\(fileName).\(UUID().uuidString).staged",
                    isDirectory: false
                )
                report(0, knownTotalExpected ?? file.sizeBytes.map { completedBeforeFile + $0 })
                do {
                    let request = GooglePlayHTTPRequest(
                        method: .get,
                        url: file.downloadURL,
                        headers: downloadHeaders(file: file, device: device)
                    )
                    let response = try await transport.download(request, to: temporaryURL) { received, expected in
                        report(max(received, 0), knownTotalExpected ?? expected.map { completedBeforeFile + $0 })
                    }
                    try GooglePlayError.throwIfNeeded(response, packageName: packageName)
                    guard try file.matchesSHA256(ofFileAt: temporaryURL) else {
                        throw GooglePlayError.invalidResponse("Downloaded \(fileName) is damaged: it does not match its SHA-256.")
                    }
                    fileSize = try FileManager.default.googlePlayFileSize(at: temporaryURL)
                    try? FileManager.default.removeItem(at: outputURL)
                    try FileManager.default.moveItem(at: temporaryURL, to: outputURL)
                } catch {
                    try? FileManager.default.removeItem(at: temporaryURL)
                    throw error
                }
            }

            let size = fileSize ?? 0
            completedBytes += file.sizeBytes ?? size
            report(file.sizeBytes ?? size, knownTotalExpected)
            apks.append(GooglePlayAPK(fileURL: outputURL))
        }

        return apks
    }

    private func downloadHeaders(file: GooglePlayDeliveryFile, device: GooglePlayDeviceState) -> [String: String] {
        var headers = [
            "Accept-Encoding": "identity",
            "User-Agent": GooglePlayHeaders.downloadUserAgent(device: device)
        ]
        if let downloadAuthCookie = file.downloadAuthCookie {
            headers["Cookie"] = downloadAuthCookie.headerValue
        }
        return headers
    }
}

private extension GooglePlayDeliveryFile {
    func matchesSHA256(ofFileAt url: URL) throws -> Bool {
        guard let sha256 else {
            return true
        }
        let digest = SHA256.hash(data: try Data(contentsOf: url, options: .alwaysMapped))
        let encoded = Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return encoded == sha256
    }
}

private extension FileManager {
    func googlePlayFileSize(at url: URL) throws -> Int64 {
        let attributes = try attributesOfItem(atPath: url.path)
        if let size = attributes[.size] as? NSNumber {
            return size.int64Value
        }
        throw GooglePlayError.invalidResponse("Downloaded file size was unavailable: \(url.path)")
    }
}

private final class GooglePlayDownloadProgressMetrics: @unchecked Sendable {
    private let minimumSpeedSampleInterval: TimeInterval = 1
    private let speedSmoothingFactor = 0.25
    private let lock = NSLock()
    private var windowStartDate: Date?
    private var windowStartBytes: Int64 = 0
    private var lastProgressBytes: Int64?
    private var lastSpeedBytesPerSecond: Double?
    private var lastETASeconds: Double?

    func annotate(_ progress: GooglePlayDownloadProgress) -> GooglePlayDownloadProgress {
        let now = Date()
        lock.lock()
        defer { lock.unlock() }

        var annotated = progress
        if windowStartDate == nil || progress.totalBytesReceived < windowStartBytes {
            windowStartDate = now
            windowStartBytes = progress.totalBytesReceived
            lastProgressBytes = progress.totalBytesReceived
            lastSpeedBytesPerSecond = nil
            lastETASeconds = nil
            return annotated
        }

        if progress.totalBytesReceived == lastProgressBytes {
            annotated.speedBytesPerSecond = lastSpeedBytesPerSecond
            annotated.etaSeconds = lastETASeconds
            return annotated
        }
        lastProgressBytes = progress.totalBytesReceived

        guard let windowStartDate else {
            return annotated
        }

        let elapsed = now.timeIntervalSince(windowStartDate)
        let bytesDelta = progress.totalBytesReceived - windowStartBytes
        guard elapsed >= minimumSpeedSampleInterval, bytesDelta > 0 else {
            annotated.speedBytesPerSecond = lastSpeedBytesPerSecond
            annotated.etaSeconds = lastETASeconds
            return annotated
        }

        let sampledSpeed = Double(bytesDelta) / elapsed
        let speed: Double
        if let lastSpeedBytesPerSecond {
            speed = lastSpeedBytesPerSecond * (1 - speedSmoothingFactor) + sampledSpeed * speedSmoothingFactor
        } else {
            speed = sampledSpeed
        }
        annotated.speedBytesPerSecond = speed
        if let total = progress.totalBytesExpected, total > progress.totalBytesReceived, speed > 1 {
            annotated.etaSeconds = Double(total - progress.totalBytesReceived) / speed
        }
        lastSpeedBytesPerSecond = annotated.speedBytesPerSecond
        lastETASeconds = annotated.etaSeconds
        self.windowStartDate = now
        windowStartBytes = progress.totalBytesReceived
        return annotated
    }
}

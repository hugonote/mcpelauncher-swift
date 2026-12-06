import Foundation
import XCTest
@testable import GooglePlayAPI

actor MockHTTPTransport: GooglePlayHTTPTransport {
    private var responses: [GooglePlayHTTPResponse] = []
    private var downloadResponses: [QueuedDownloadResponse] = []
    private var requests: [GooglePlayHTTPRequest] = []

    func enqueue(_ response: GooglePlayHTTPResponse) {
        responses.append(response)
    }

    func enqueueDownload(
        _ response: GooglePlayHTTPResponse,
        progressSteps: [MockDownloadProgressStep]? = nil
    ) {
        downloadResponses.append(QueuedDownloadResponse(response: response, progressSteps: progressSteps))
    }

    func recordedRequests() -> [GooglePlayHTTPRequest] {
        requests
    }

    func send(_ request: GooglePlayHTTPRequest) async throws -> GooglePlayHTTPResponse {
        requests.append(request)
        guard !responses.isEmpty else {
            throw MockHTTPTransportError.missingResponse
        }
        return responses.removeFirst()
    }

    func download(
        _ request: GooglePlayHTTPRequest,
        to outputURL: URL,
        progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    ) async throws -> GooglePlayHTTPResponse {
        requests.append(request)
        guard !downloadResponses.isEmpty else {
            throw MockHTTPTransportError.missingDownloadResponse
        }
        let queued = downloadResponses.removeFirst()
        if let progressSteps = queued.progressSteps {
            for step in progressSteps {
                if step.delayNanoseconds > 0 {
                    try await Task.sleep(nanoseconds: step.delayNanoseconds)
                }
                progress(step.bytesReceived, step.totalBytesExpected)
            }
        } else {
            progress(Int64(queued.response.body.count), Int64(queued.response.body.count))
        }
        if (200..<300).contains(queued.response.statusCode) {
            try queued.response.body.write(to: outputURL, options: [.atomic])
            var response = queued.response
            response.body = Data()
            return response
        }
        return queued.response
    }
}

private struct QueuedDownloadResponse: Sendable {
    var response: GooglePlayHTTPResponse
    var progressSteps: [MockDownloadProgressStep]?
}

struct MockDownloadProgressStep: Sendable {
    var bytesReceived: Int64
    var totalBytesExpected: Int64?
    var delayNanoseconds: UInt64 = 0
}

enum MockHTTPTransportError: Error {
    case missingResponse
    case missingDownloadResponse
}

final class ProgressBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [GooglePlayDownloadProgress] = []

    func append(_ value: GooglePlayDownloadProgress) {
        lock.lock()
        storage.append(value)
        lock.unlock()
    }

    var values: [GooglePlayDownloadProgress] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}

extension XCTestCase {
    func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GooglePlayAPITests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }
}

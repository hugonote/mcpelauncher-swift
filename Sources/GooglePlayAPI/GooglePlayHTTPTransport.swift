import Foundation

enum GooglePlayHTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
}

struct GooglePlayHTTPRequest: Sendable, Equatable {
    var method: GooglePlayHTTPMethod
    var url: URL
    var headers: [String: String] = [:]
    var body: Data?

    func urlRequest() -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        request.httpBody = body
        return request
    }
}

struct GooglePlayHTTPResponse: Sendable, Equatable {
    var statusCode: Int
    var body = Data()

    var utf8Body: String? {
        guard !body.isEmpty else {
            return nil
        }
        return String(data: body, encoding: .utf8)
    }

    var errorMessage: String? {
        if let wrapper = try? GooglePlay_DFE_ResponseWrapper(googlePlayBody: body),
           let message = wrapper.commands?.displayErrorMessage, !message.isEmpty {
            return message
        }
        return utf8Body.map { String($0.prefix(200)) }
    }
}

private extension URLSessionConfiguration {
    static var googlePlayNoCache: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpMaximumConnectionsPerHost = 2
        return configuration
    }
}

protocol GooglePlayHTTPTransport: Sendable {
    func send(_ request: GooglePlayHTTPRequest) async throws -> GooglePlayHTTPResponse

    func download(
        _ request: GooglePlayHTTPRequest,
        to outputURL: URL,
        progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    ) async throws -> GooglePlayHTTPResponse
}

final class URLSessionGooglePlayHTTPTransport: GooglePlayHTTPTransport, Sendable {
    private let session = URLSession(configuration: .googlePlayNoCache)
    private let maxErrorBodyBytes = 64 * 1024

    func send(_ request: GooglePlayHTTPRequest) async throws -> GooglePlayHTTPResponse {
        let (data, response) = try await session.data(for: request.urlRequest())
        guard let httpResponse = response as? HTTPURLResponse else {
            throw GooglePlayError.invalidResponse("URLSession response was not HTTP.")
        }
        return GooglePlayHTTPResponse(
            statusCode: httpResponse.statusCode,
            body: data
        )
    }

    func download(
        _ request: GooglePlayHTTPRequest,
        to outputURL: URL,
        progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    ) async throws -> GooglePlayHTTPResponse {
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let reporter = GooglePlayDownloadProgressReporter(progress: progress)
        let heartbeat = reporter.startHeartbeat()
        defer { heartbeat.cancel() }

        let temporaryURL = outputURL
            .deletingLastPathComponent()
            .appendingPathComponent(".\(outputURL.lastPathComponent).\(UUID().uuidString).download", isDirectory: false)
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        let maxErrorBodyBytes = maxErrorBodyBytes
        func attempt(_ urlRequest: URLRequest) async throws -> GooglePlayDataDownload {
            let delegate = GooglePlayDataDownloadDelegate(
                temporaryURL: temporaryURL,
                maxErrorBodyBytes: maxErrorBodyBytes,
                progress: { received, expected in
                    reporter.update(bytesReceived: received, totalBytesExpected: expected)
                }
            )
            let delegateQueue = OperationQueue()
            delegateQueue.name = "GooglePlayAPI.DownloadDelegate"
            delegateQueue.maxConcurrentOperationCount = 1
            delegateQueue.qualityOfService = .utility
            let downloadSession = URLSession(
                configuration: .googlePlayNoCache,
                delegate: delegate,
                delegateQueue: delegateQueue
            )
            defer { downloadSession.invalidateAndCancel() }
            return try await delegate.download(request: urlRequest, session: downloadSession)
        }

        let download: GooglePlayDataDownload
        do {
            download = try await attempt(request.urlRequest())
        } catch let unanswered as GooglePlayUnansweredCacheServer {
            var retry = request.urlRequest()
            retry.url = unanswered.fallbackURL
            download = try await attempt(retry)
        }
        let isSuccess = (200..<300).contains(download.response.statusCode)
        reporter.update(bytesReceived: download.bytesReceived, totalBytesExpected: download.expectedBytes)

        if isSuccess {
            try? FileManager.default.removeItem(at: outputURL)
            try FileManager.default.moveItem(at: temporaryURL, to: outputURL)
            return GooglePlayHTTPResponse(statusCode: download.response.statusCode)
        }

        return GooglePlayHTTPResponse(
            statusCode: download.response.statusCode,
            body: download.errorBody
        )
    }
}

private final class GooglePlayDownloadProgressReporter: @unchecked Sendable {
    private let lock = NSLock()
    private let progress: @Sendable (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    private var latestBytesReceived: Int64 = 0
    private var latestTotalBytesExpected: Int64?
    private var hasProgress = false

    init(progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void) {
        self.progress = progress
    }

    func update(bytesReceived: Int64, totalBytesExpected: Int64?) {
        lock.lock()
        latestBytesReceived = max(bytesReceived, 0)
        latestTotalBytesExpected = totalBytesExpected
        hasProgress = true
        let bytes = latestBytesReceived
        let total = latestTotalBytesExpected
        lock.unlock()

        progress(bytes, total)
    }

    func startHeartbeat() -> Task<Void, Never> {
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else {
                    return
                }

                let snapshot = snapshotForHeartbeat()
                guard let snapshot else {
                    continue
                }
                progress(snapshot.bytesReceived, snapshot.totalBytesExpected)
            }
        }
    }

    private func snapshotForHeartbeat() -> (bytesReceived: Int64, totalBytesExpected: Int64?)? {
        lock.lock()
        defer { lock.unlock() }

        guard hasProgress else {
            hasProgress = true
            return (0, nil)
        }
        return (latestBytesReceived, latestTotalBytesExpected)
    }
}

private struct GooglePlayUnansweredCacheServer: Error {
    var fallbackURL: URL
}

extension URL {
    var googlePlayFallbackCacheServerURL: URL? {
        guard var components = URLComponents(url: self, resolvingAgainstBaseURL: false),
              let host = components.host,
              let servers = components.queryItems?.first(where: { $0.name == "mn" })?.value?.split(separator: ","),
              let current = servers.first(where: { host.contains("---\($0).") }),
              let fallback = servers.first(where: { $0 != current }) else {
            return nil
        }
        components.host = host.replacingOccurrences(of: "---\(current).", with: "---\(fallback).")
        return components.url
    }
}

private struct GooglePlayDataDownload: Sendable {
    var response: HTTPURLResponse
    var bytesReceived: Int64
    var expectedBytes: Int64?
    var errorBody: Data
}

private final class GooglePlayDataDownloadDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let temporaryURL: URL
    private let maxErrorBodyBytes: Int
    private let progress: @Sendable (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<GooglePlayDataDownload, Error>?
    private var response: HTTPURLResponse?
    private var fileHandle: FileHandle?
    private var dataTask: URLSessionDataTask?
    private var bytesReceived: Int64 = 0
    private var expectedBytes: Int64?
    private var errorBody = Data()
    private var storedError: Error?
    private var redirectTarget: URL?
    private let firstAnswerTimeout: TimeInterval = 5

    init(
        temporaryURL: URL,
        maxErrorBodyBytes: Int,
        progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    ) {
        self.temporaryURL = temporaryURL
        self.maxErrorBodyBytes = maxErrorBodyBytes
        self.progress = progress
    }

    func download(request: URLRequest, session: URLSession) async throws -> GooglePlayDataDownload {
        FileManager.default.createFile(atPath: temporaryURL.path, contents: nil)
        fileHandle = try FileHandle(forWritingTo: temporaryURL)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = session.dataTask(with: request)
                lock.lock()
                self.continuation = continuation
                dataTask = task
                let shouldCancel = storedError is CancellationError
                lock.unlock()

                if shouldCancel {
                    task.cancel()
                } else {
                    task.resume()
                    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + firstAnswerTimeout) { [weak self] in
                        self?.switchServerIfUnanswered()
                    }
                }
            }
        } onCancel: {
            cancel()
        }
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        guard let httpResponse = response as? HTTPURLResponse else {
            storeError(GooglePlayError.invalidResponse("URLSession response was not HTTP."))
            completionHandler(.cancel)
            return
        }

        lock.lock()
        self.response = httpResponse
        expectedBytes = httpResponse.expectedContentLength >= 0 ? httpResponse.expectedContentLength : nil
        let expected = expectedBytes
        lock.unlock()

        progress(0, expected)
        completionHandler(.allow)
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive data: Data
    ) {
        do {
            try fileHandle?.write(contentsOf: data)
        } catch {
            storeError(error)
            dataTask.cancel()
            return
        }

        lock.lock()
        bytesReceived += Int64(data.count)
        let bytes = bytesReceived
        let expected = expectedBytes
        if response.map({ !(200..<300).contains($0.statusCode) }) == true,
           errorBody.count < maxErrorBodyBytes {
            errorBody.append(data.prefix(maxErrorBodyBytes - errorBody.count))
        }
        lock.unlock()

        progress(bytes, expected)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        try? fileHandle?.close()
        fileHandle = nil

        lock.lock()
        let continuation = continuation
        self.continuation = nil
        dataTask = nil
        let storedError = self.storedError
        let response = self.response
        let bytesReceived = self.bytesReceived
        let expectedBytes = self.expectedBytes
        let errorBody = self.errorBody
        lock.unlock()

        if let storedError {
            continuation?.resume(throwing: storedError)
            return
        }
        if let error {
            continuation?.resume(throwing: error)
            return
        }
        guard let response else {
            continuation?.resume(throwing: GooglePlayError.invalidResponse("URLSession response was not HTTP."))
            return
        }

        continuation?.resume(returning: GooglePlayDataDownload(
            response: response,
            bytesReceived: bytesReceived,
            expectedBytes: expectedBytes,
            errorBody: errorBody
        ))
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        lock.lock()
        redirectTarget = request.url
        lock.unlock()
        completionHandler(request)
    }

    private func switchServerIfUnanswered() {
        lock.lock()
        var task: URLSessionDataTask?
        if response == nil, storedError == nil, continuation != nil,
           let fallbackURL = redirectTarget?.googlePlayFallbackCacheServerURL {
            storedError = GooglePlayUnansweredCacheServer(fallbackURL: fallbackURL)
            task = dataTask
        }
        lock.unlock()
        task?.cancel()
    }

    private func storeError(_ error: Error) {
        lock.lock()
        if storedError == nil {
            storedError = error
        }
        lock.unlock()
    }

    private func cancel() {
        lock.lock()
        if storedError == nil {
            storedError = CancellationError()
        }
        let task = dataTask
        lock.unlock()

        task?.cancel()
    }
}

struct GooglePlayRetryingHTTPTransport: GooglePlayHTTPTransport {
    var base: any GooglePlayHTTPTransport
    private let maxRetries = 2
    private let initialDelayNanoseconds: UInt64 = 100_000_000

    func download(
        _ request: GooglePlayHTTPRequest,
        to outputURL: URL,
        progress: @Sendable @escaping (_ bytesReceived: Int64, _ totalBytesExpected: Int64?) -> Void
    ) async throws -> GooglePlayHTTPResponse {
        try await base.download(request, to: outputURL, progress: progress)
    }

    func send(_ request: GooglePlayHTTPRequest) async throws -> GooglePlayHTTPResponse {
        var attempt = 0
        var delay = initialDelayNanoseconds

        while true {
            do {
                let response = try await base.send(request)
                guard shouldRetry(request: request, response: response, attempt: attempt) else {
                    return response
                }
            } catch {
                guard shouldRetry(request: request, error: error, attempt: attempt) else {
                    throw error
                }
            }

            attempt += 1
            try await Task.sleep(nanoseconds: delay)
            delay = min(delay * 2, 2_000_000_000)
        }
    }

    private func shouldRetry(
        request: GooglePlayHTTPRequest,
        response: GooglePlayHTTPResponse,
        attempt: Int
    ) -> Bool {
        request.method == .get
            && attempt < maxRetries
            && (response.statusCode == 429 || (500...599).contains(response.statusCode))
    }

    private func shouldRetry(
        request: GooglePlayHTTPRequest,
        error: Error,
        attempt: Int
    ) -> Bool {
        guard request.method == .get, attempt < maxRetries else {
            return false
        }
        guard let urlError = error as? URLError else {
            return false
        }
        switch urlError.code {
        case .timedOut,
             .networkConnectionLost,
             .notConnectedToInternet,
             .cannotConnectToHost,
             .dnsLookupFailed,
             .resourceUnavailable,
             .badServerResponse:
            return true
        default:
            return false
        }
    }
}

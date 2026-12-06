import Foundation
import Network
import XCTest
@testable import GooglePlayAPI

final class URLSessionGooglePlayHTTPTransportTests: XCTestCase {
    private let body = Data((0..<200_000).map { UInt8(truncatingIfNeeded: $0) })

    func testDownloadSavesTheFileAndAFailedOneLeavesNothingBehind() async throws {
        let body = body
        let server = try await LocalHTTPServer { request, _ in
            request.hasPrefix("GET /game.apk")
                ? httpResponse("200 OK", body: body)
                : httpResponse("403 Forbidden", body: Data("not purchased".utf8))
        }
        defer { server.stop() }
        let directory = try temporaryDirectory()
        let outputURL = directory.appendingPathComponent("game.apk", isDirectory: false)
        let progress = ProgressBox()

        let failed = try await URLSessionGooglePlayHTTPTransport().download(
            GooglePlayHTTPRequest(method: .get, url: server.url("/missing.apk")),
            to: outputURL,
            progress: { _, _ in }
        )

        XCTAssertEqual(failed.statusCode, 403)
        XCTAssertEqual(failed.utf8Body, "not purchased")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])

        let saved = try await URLSessionGooglePlayHTTPTransport().download(
            GooglePlayHTTPRequest(method: .get, url: server.url("/game.apk")),
            to: outputURL
        ) { received, expected in
            progress.append(GooglePlayDownloadProgress(totalBytesReceived: received, totalBytesExpected: expected))
        }

        XCTAssertEqual(saved.statusCode, 200)
        XCTAssertEqual(try Data(contentsOf: outputURL), body)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["game.apk"])
        XCTAssertEqual(progress.values.last?.totalBytesReceived, Int64(body.count))
        XCTAssertEqual(progress.values.last?.totalBytesExpected, Int64(body.count))
    }

    func testDownloadSwitchesToTheOtherCacheServerWhenTheFirstNeverAnswers() async throws {
        let body = body
        let server = try await LocalHTTPServer { request, port in
            if request.hasPrefix("GET /start") {
                return httpResponse(
                    "302 Found",
                    headers: ["Location": "http://rr1---sn-aaa.localhost:\(port)/cache?mn=sn-aaa,sn-bbb"]
                )
            }
            return request.contains("sn-bbb.localhost") ? httpResponse("200 OK", body: body) : nil
        }
        defer { server.stop() }
        let outputURL = try temporaryDirectory().appendingPathComponent("game.apk", isDirectory: false)

        let response = try await URLSessionGooglePlayHTTPTransport().download(
            GooglePlayHTTPRequest(method: .get, url: server.url("/start")),
            to: outputURL,
            progress: { _, _ in }
        )

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(try Data(contentsOf: outputURL), body)
    }
}

private func httpResponse(_ status: String, headers: [String: String] = [:], body: Data = Data()) -> Data {
    var head = "HTTP/1.1 \(status)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n"
    for (name, value) in headers {
        head += "\(name): \(value)\r\n"
    }
    return Data((head + "\r\n").utf8) + body
}

private final class LocalHTTPServer: @unchecked Sendable {
    typealias Responder = @Sendable (_ request: String, _ port: UInt16) -> Data?

    private let listener: NWListener
    private let port: UInt16

    init(respond: @escaping Responder) async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak listener] connection in
            connection.start(queue: .global())
            Self.answer(connection, received: Data(), port: listener?.port?.rawValue ?? 0, respond: respond)
        }
        port = try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { [weak listener] state in
                switch state {
                case .ready:
                    listener?.stateUpdateHandler = nil
                    continuation.resume(returning: listener?.port?.rawValue ?? 0)
                case .failed(let error):
                    listener?.stateUpdateHandler = nil
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.start(queue: .global())
        }
        self.listener = listener
    }

    func url(_ path: String) -> URL {
        URL(string: "http://127.0.0.1:\(port)\(path)")!
    }

    func stop() {
        listener.cancel()
    }

    private static func answer(_ connection: NWConnection, received: Data, port: UInt16, respond: @escaping Responder) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, isComplete, error in
            let received = received + (data ?? Data())
            guard received.range(of: Data("\r\n\r\n".utf8)) != nil else {
                if error == nil, !isComplete {
                    answer(connection, received: received, port: port, respond: respond)
                }
                return
            }
            guard let response = respond(String(decoding: received, as: UTF8.self), port) else {
                connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { _, _, _, _ in
                    connection.cancel()
                }
                return
            }
            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }
}

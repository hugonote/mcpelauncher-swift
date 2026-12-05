import Foundation

public struct ProcessResult: Equatable, Sendable {
    public var status: Int32
    public var stderr: Data

    public init(status: Int32, stderr: Data) {
        self.status = status
        self.stderr = stderr
    }

    public var stderrString: String {
        String(data: stderr, encoding: .utf8) ?? ""
    }
}

public protocol ProcessRunning: Sendable {
    func run(executableURL: URL, arguments: [String]) throws -> ProcessResult
}

extension ProcessRunning {
    func runDitto(_ arguments: [String]) throws -> String? {
        let result = try run(executableURL: URL(fileURLWithPath: "/usr/bin/ditto"), arguments: arguments)
        return result.status == 0 ? nil : result.stderrString
    }
}

public struct FoundationProcessRunner: ProcessRunning {
    public init() {}

    public func run(executableURL: URL, arguments: [String]) throws -> ProcessResult {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments

        let stderr = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = stderr

        try process.run()
        let stderrData = try stderr.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()

        return ProcessResult(status: process.terminationStatus, stderr: stderrData)
    }
}

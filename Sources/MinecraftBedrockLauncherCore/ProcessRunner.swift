import Foundation

public struct ProcessResult: Equatable, Sendable {
    public var status: Int32
    public var stdout: Data
    public var stderr: Data

    public init(status: Int32, stdout: Data, stderr: Data) {
        self.status = status
        self.stdout = stdout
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
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()

        let group = DispatchGroup()
        let stdoutData = ProcessOutputBuffer()
        let stderrData = ProcessOutputBuffer()
        Self.drain(stdout.fileHandleForReading, into: stdoutData, group: group)
        Self.drain(stderr.fileHandleForReading, into: stderrData, group: group)

        if let input, let stdin {
            stdin.fileHandleForWriting.write(input)
            try? stdin.fileHandleForWriting.close()
        }

        process.waitUntilExit()
        group.wait()

        return ProcessResult(status: process.terminationStatus, stdout: stdoutData.data(), stderr: stderrData.data())
    }

    private static func drain(_ fileHandle: FileHandle, into output: ProcessOutputBuffer, group: DispatchGroup) {
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            while true {
                let chunk = fileHandle.availableData
                if chunk.isEmpty {
                    break
                }
                output.append(chunk)
            }
            group.leave()
        }
    }
}

private final class ProcessOutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func append(_ data: Data) {
        lock.lock()
        buffer.append(data)
        lock.unlock()
    }

    func data() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return buffer
    }
}

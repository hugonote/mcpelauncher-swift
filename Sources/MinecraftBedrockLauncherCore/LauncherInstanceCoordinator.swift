import CoreFoundation
import Foundation

public final class LauncherInstanceCoordinator: @unchecked Sendable {
    public enum Role: Sendable {
        case primary
        case secondary
        case failed(String)
    }

    public typealias RequestHandler = @Sendable ([URL]) -> Void

    public let role: Role

    private static let portName = "local.minecraft.bedrock.swiftlauncher.instance"
    private static let forwardTimeout: TimeInterval = 3

    private let requestState = LauncherInstanceRequestState()
    private var localPort: CFMessagePort?

    public init() {
        if CFMessagePortCreateRemote(nil, Self.portName as CFString) != nil {
            role = .secondary
            return
        }

        var context = CFMessagePortContext(
            version: 0,
            info: Unmanaged.passUnretained(requestState).toOpaque(),
            retain: launcherInstanceRetainState,
            release: launcherInstanceReleaseState,
            copyDescription: nil
        )
        let port = CFMessagePortCreateLocal(
            nil,
            Self.portName as CFString,
            launcherInstanceMessagePortCallback,
            &context,
            nil
        )
        guard let port else {
            role = CFMessagePortCreateRemote(nil, Self.portName as CFString) == nil
                ? .failed("Could not create the instance message port.")
                : .secondary
            return
        }
        localPort = port
        CFMessagePortSetDispatchQueue(
            port,
            DispatchQueue(label: "MinecraftBedrockLauncher.InstanceMessagePort")
        )
        role = .primary
    }

    public func setRequestHandler(_ handler: @escaping RequestHandler) {
        requestState.setHandler(handler)
    }

    public func forward(_ urls: [URL]) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            let request = LauncherInstanceWireRequest(paths: urls.filter(\.isFileURL).map(\.path))
            guard let payload = try? PropertyListEncoder().encode(request),
                  payload.count <= LauncherInstanceWireRequest.maximumPayloadSize,
                  let remotePort = CFMessagePortCreateRemote(nil, Self.portName as CFString) else {
                return false
            }

            var reply: Unmanaged<CFData>?
            let status = CFMessagePortSendRequest(
                remotePort,
                0,
                payload as CFData,
                Self.forwardTimeout,
                Self.forwardTimeout,
                CFRunLoopMode.defaultMode.rawValue,
                &reply
            )
            guard status == kCFMessagePortSuccess, let reply else {
                return false
            }
            return reply.takeRetainedValue() as Data == Data([1])
        }.value
    }

    public func shutdown() {
        requestState.clear()

        if let localPort {
            CFMessagePortInvalidate(localPort)
        }
        localPort = nil
    }
}

private struct LauncherInstanceWireRequest: Codable {
    static let maximumPayloadSize = 1024 * 1024

    var paths: [String]
}

private final class LauncherInstanceRequestState: @unchecked Sendable {
    private let lock = NSLock()
    private var handler: LauncherInstanceCoordinator.RequestHandler?
    private var pendingRequests: [[URL]] = []

    func setHandler(_ handler: @escaping LauncherInstanceCoordinator.RequestHandler) {
        lock.lock()
        self.handler = handler
        let requests = pendingRequests
        pendingRequests.removeAll()
        lock.unlock()

        requests.forEach(handler)
    }

    func receive(_ urls: [URL]) {
        lock.lock()
        guard let handler else {
            pendingRequests.append(urls)
            lock.unlock()
            return
        }
        lock.unlock()
        handler(urls)
    }

    func clear() {
        lock.lock()
        handler = nil
        pendingRequests.removeAll()
        lock.unlock()
    }
}

private func launcherInstanceRetainState(_ info: UnsafeRawPointer?) -> UnsafeRawPointer? {
    guard let info else {
        return nil
    }
    return UnsafeRawPointer(
        Unmanaged<LauncherInstanceRequestState>.fromOpaque(info).retain().toOpaque()
    )
}

private func launcherInstanceReleaseState(_ info: UnsafeRawPointer?) {
    guard let info else {
        return
    }
    Unmanaged<LauncherInstanceRequestState>.fromOpaque(info).release()
}

private func launcherInstanceMessagePortCallback(
    _ local: CFMessagePort?,
    _ messageID: Int32,
    _ data: CFData?,
    _ info: UnsafeMutableRawPointer?
) -> Unmanaged<CFData>? {
    guard let data,
          CFDataGetLength(data) <= LauncherInstanceWireRequest.maximumPayloadSize,
          let info,
          let request = try? PropertyListDecoder().decode(
              LauncherInstanceWireRequest.self,
              from: data as Data
          ) else {
        return nil
    }

    let state = Unmanaged<LauncherInstanceRequestState>
        .fromOpaque(info)
        .takeUnretainedValue()
    state.receive(request.paths.map(URL.init(fileURLWithPath:)))
    return Unmanaged.passRetained(Data([1]) as CFData)
}

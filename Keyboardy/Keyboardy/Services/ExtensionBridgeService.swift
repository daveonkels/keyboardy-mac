import Foundation
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "ExtensionBridge")

/// Data received from the browser extension content script.
struct ExtensionClickInfo: Sendable {
    let label: String
    let role: String
    let url: String
    let ariaKeyShortcuts: String?
    let accessKey: String?
    let title: String?
    let dataShortcut: String?
    let tagName: String
}

/// Unix domain socket server that receives click data from the KeyboardyNativeHost bridge.
///
/// Architecture: Browser Extension → Native Messaging → KeyboardyNativeHost CLI → Unix Socket → this service.
///
/// The socket server runs on a background DispatchQueue. Decoded messages are dispatched to
/// @MainActor via the `onExtensionClick` callback.
@MainActor
final class ExtensionBridgeService {
    private let socketPath: String
    private var serverFD: Int32 = -1
    private var clientFDs: [Int32] = []
    private let queue = DispatchQueue(label: "com.keyboardy.extensionbridge", qos: .userInitiated)
    private var isRunning = false

    /// True when at least one native host client is connected.
    private(set) var isConnected: Bool = false {
        didSet {
            if oldValue != isConnected {
                logger.info("Extension bridge connected: \(self.isConnected)")
                onConnectionChanged?(isConnected)
            }
        }
    }

    /// Called on @MainActor when a click message is received from the extension.
    var onExtensionClick: (@MainActor @Sendable (ExtensionClickInfo) -> Void)?

    /// Called on @MainActor when connection state changes.
    var onConnectionChanged: (@MainActor @Sendable (Bool) -> Void)?

    init() {
        let appSupport = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Keyboardy")
        self.socketPath = appSupport.appendingPathComponent("keyboardy.sock").path
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true

        let path = socketPath
        let q = queue

        // Capture self weakly for the background work
        let weakSelf = WeakBox(self)

        q.async {
            // Create socket directory
            let dir = (path as NSString).deletingLastPathComponent
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

            // Remove stale socket file
            unlink(path)

            // Create socket
            let fd = socket(AF_UNIX, SOCK_STREAM, 0)
            guard fd >= 0 else {
                logger.error("Failed to create socket: \(errno)")
                return
            }

            // Bind
            var addr = sockaddr_un()
            addr.sun_family = sa_family_t(AF_UNIX)
            let pathBytes = path.utf8CString
            guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
                logger.error("Socket path too long")
                close(fd)
                return
            }
            withUnsafeMutablePointer(to: &addr.sun_path) { sunPath in
                sunPath.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                    for (i, byte) in pathBytes.enumerated() {
                        dest[i] = byte
                    }
                }
            }

            let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
            let bindResult = withUnsafePointer(to: &addr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    bind(fd, sockPtr, addrLen)
                }
            }
            guard bindResult == 0 else {
                logger.error("Failed to bind socket: \(errno)")
                close(fd)
                return
            }

            // Listen
            guard listen(fd, 5) == 0 else {
                logger.error("Failed to listen on socket: \(errno)")
                close(fd)
                return
            }

            Task { @MainActor in
                weakSelf.value?.serverFD = fd
            }

            logger.info("Extension bridge listening on \(path)")

            // Accept loop
            while true {
                var clientAddr = sockaddr_un()
                var clientAddrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
                let clientFD = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        accept(fd, sockPtr, &clientAddrLen)
                    }
                }

                guard clientFD >= 0 else {
                    if errno == EBADF || errno == EINVAL {
                        // Socket was closed — clean shutdown
                        break
                    }
                    logger.warning("Accept failed: \(errno), retrying...")
                    continue
                }

                logger.info("Extension bridge: client connected (fd=\(clientFD))")

                Task { @MainActor in
                    weakSelf.value?.clientFDs.append(clientFD)
                    weakSelf.value?.isConnected = true
                }

                // Handle client on a new queue
                let clientQueue = DispatchQueue(label: "com.keyboardy.extensionbridge.client.\(clientFD)", qos: .userInitiated)
                clientQueue.async {
                    Self.handleClient(fd: clientFD, weakSelf: weakSelf)
                }
            }
        }
    }

    func stop() {
        isRunning = false
        if serverFD >= 0 {
            close(serverFD)
            serverFD = -1
        }
        for fd in clientFDs {
            close(fd)
        }
        clientFDs.removeAll()
        isConnected = false
        unlink(socketPath)
    }

    // MARK: - Client Handling (runs on background queue)

    private nonisolated static func handleClient(fd: Int32, weakSelf: WeakBox<ExtensionBridgeService>) {
        defer {
            close(fd)
            Task { @MainActor in
                weakSelf.value?.clientFDs.removeAll { $0 == fd }
                weakSelf.value?.isConnected = !(weakSelf.value?.clientFDs.isEmpty ?? true)
            }
            logger.info("Extension bridge: client disconnected (fd=\(fd))")
        }

        while true {
            // Read 4-byte length header
            var headerBuf = [UInt8](repeating: 0, count: 4)
            let headerRead = readFully(fd: fd, buffer: &headerBuf, count: 4)
            guard headerRead == 4 else { return }

            let length = headerBuf.withUnsafeBufferPointer { ptr in
                ptr.baseAddress!.withMemoryRebound(to: UInt32.self, capacity: 1) { $0.pointee.littleEndian }
            }

            guard length > 0, length < 1_048_576 else { return } // 1 MB sanity

            // Read JSON payload
            var payloadBuf = [UInt8](repeating: 0, count: Int(length))
            let payloadRead = readFully(fd: fd, buffer: &payloadBuf, count: Int(length))
            guard payloadRead == Int(length) else { return }

            let data = Data(payloadBuf)

            // Decode JSON
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  json["type"] as? String == "click",
                  let label = json["label"] as? String,
                  !label.isEmpty else {
                continue
            }

            let clickInfo = ExtensionClickInfo(
                label: label,
                role: json["role"] as? String ?? "unknown",
                url: json["url"] as? String ?? "",
                ariaKeyShortcuts: json["ariaKeyShortcuts"] as? String,
                accessKey: json["accessKey"] as? String,
                title: json["title"] as? String,
                dataShortcut: json["dataShortcut"] as? String,
                tagName: json["tagName"] as? String ?? "UNKNOWN"
            )

            Task { @MainActor in
                weakSelf.value?.onExtensionClick?(clickInfo)
            }
        }
    }

    /// Read exactly `count` bytes from a file descriptor, handling partial reads.
    private nonisolated static func readFully(fd: Int32, buffer: inout [UInt8], count: Int) -> Int {
        var totalRead = 0
        while totalRead < count {
            let n = buffer.withUnsafeMutableBufferPointer { ptr in
                read(fd, ptr.baseAddress! + totalRead, count - totalRead)
            }
            if n <= 0 { return totalRead }
            totalRead += n
        }
        return totalRead
    }
}

/// Non-Sendable weak reference box for capturing @MainActor objects in background closures.
private final class WeakBox<T: AnyObject>: @unchecked Sendable {
    weak var value: T?
    init(_ value: T) { self.value = value }
}

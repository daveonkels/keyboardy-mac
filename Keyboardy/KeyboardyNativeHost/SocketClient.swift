import Foundation

/// Unix domain socket client for connecting to the Keyboardy app.
final class SocketClient {
    private var fd: Int32 = -1

    /// Connect to a Unix domain socket at the given path.
    /// Returns true on success.
    func connect(to path: String) -> Bool {
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)

        let pathBytes = path.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: addr.sun_path) else {
            close(fd)
            fd = -1
            return false
        }

        withUnsafeMutablePointer(to: &addr.sun_path) { sunPath in
            sunPath.withMemoryRebound(to: CChar.self, capacity: pathBytes.count) { dest in
                for (i, byte) in pathBytes.enumerated() {
                    dest[i] = byte
                }
            }
        }

        let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Foundation.connect(fd, sockPtr, addrLen)
            }
        }

        if result != 0 {
            close(fd)
            fd = -1
            return false
        }

        return true
    }

    /// Send data over the connected socket.
    /// Returns true on success.
    func send(_ data: Data) -> Bool {
        guard fd >= 0 else { return false }
        return data.withUnsafeBytes { ptr in
            guard let base = ptr.baseAddress else { return false }
            let written = Darwin.send(fd, base, data.count, 0)
            return written == data.count
        }
    }

    /// Disconnect and close the socket.
    func disconnect() {
        if fd >= 0 {
            close(fd)
            fd = -1
        }
    }

    deinit {
        disconnect()
    }
}

import Foundation

/// Reads and writes native messaging protocol messages (4-byte little-endian length prefix + JSON).
/// Used for Chrome/Firefox native messaging on stdin/stdout.
final class NativeMessageIO {
    private let input = FileHandle.standardInput
    private let output = FileHandle.standardOutput

    /// Read a single native message from stdin.
    /// Returns the JSON payload as Data, or nil on EOF/error.
    func readMessage() -> Data? {
        // Read 4-byte length header
        let headerData = input.readData(ofLength: 4)
        guard headerData.count == 4 else { return nil }

        let length = headerData.withUnsafeBytes { ptr in
            ptr.load(as: UInt32.self).littleEndian
        }

        guard length > 0, length < 1_048_576 else { return nil } // 1 MB sanity limit

        // Read the JSON payload
        let payload = input.readData(ofLength: Int(length))
        guard payload.count == Int(length) else { return nil }

        return payload
    }

    /// Write a native message to stdout.
    func writeMessage(_ data: Data) {
        var length = UInt32(data.count).littleEndian
        let header = Data(bytes: &length, count: 4)
        output.write(header)
        output.write(data)
    }
}

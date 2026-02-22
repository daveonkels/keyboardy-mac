import Foundation

// KeyboardyNativeHost — Native Messaging bridge
// Reads length-prefixed JSON from stdin (browser native messaging protocol),
// forwards raw bytes over Unix domain socket to the Keyboardy app.
// Exits when stdin closes (browser closes the port).

let socketPath: String = {
    let appSupport = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Keyboardy")
    return appSupport.appendingPathComponent("keyboardy.sock").path
}()

let io = NativeMessageIO()
let client = SocketClient()

// Connect to the Keyboardy app socket
guard client.connect(to: socketPath) else {
    FileHandle.standardError.write(Data("Failed to connect to Keyboardy socket at \(socketPath)\n".utf8))
    exit(1)
}

// Read messages from stdin and forward to socket
while let messageData = io.readMessage() {
    // Forward the raw JSON bytes with 4-byte length prefix (same protocol)
    var length = UInt32(messageData.count).littleEndian
    let header = Data(bytes: &length, count: 4)
    guard client.send(header + messageData) else {
        FileHandle.standardError.write(Data("Failed to send to socket, exiting\n".utf8))
        break
    }
}

client.disconnect()
exit(0)

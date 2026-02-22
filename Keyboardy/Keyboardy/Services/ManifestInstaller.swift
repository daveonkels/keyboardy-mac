import Foundation
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "ManifestInstaller")

/// Writes native messaging host manifests for Chrome and Firefox.
/// Called on app launch to ensure the manifests point to the correct binary path.
@MainActor
enum ManifestInstaller {
    private static let hostName = "com.keyboardy.nativehost"

    /// Chrome extension ID placeholder — replace with actual extension ID after publishing.
    /// For development with unpacked extension, use the extension ID from chrome://extensions.
    /// Use "*" during development to allow any extension.
    private static let chromeExtensionOrigin = "chrome-extension://*/"

    /// Firefox extension ID — must match browser_specific_settings.gecko.id in manifest.json.
    private static let firefoxExtensionID = "keyboardy@keyboardy.com"

    /// Install native messaging host manifests for all supported browsers.
    static func installIfNeeded() {
        let hostBinaryPath = Bundle.main.bundlePath + "/Contents/Helpers/KeyboardyNativeHost"

        installChrome(hostBinaryPath: hostBinaryPath)
        installFirefox(hostBinaryPath: hostBinaryPath)
        installZen(hostBinaryPath: hostBinaryPath)
    }

    // MARK: - Chrome

    private static func installChrome(hostBinaryPath: String) {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts")

        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Keyboardy native messaging host",
            "path": hostBinaryPath,
            "type": "stdio",
            "allowed_origins": [chromeExtensionOrigin],
        ]

        writeManifest(manifest, to: dir.appendingPathComponent("\(hostName).json"))
    }

    // MARK: - Firefox

    private static func installFirefox(hostBinaryPath: String) {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Mozilla/NativeMessagingHosts")

        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Keyboardy native messaging host",
            "path": hostBinaryPath,
            "type": "stdio",
            "allowed_extensions": [firefoxExtensionID],
        ]

        writeManifest(manifest, to: dir.appendingPathComponent("\(hostName).json"))
    }

    // MARK: - Zen Browser

    private static func installZen(hostBinaryPath: String) {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/zen/NativeMessagingHosts")

        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Keyboardy native messaging host",
            "path": hostBinaryPath,
            "type": "stdio",
            "allowed_extensions": [firefoxExtensionID],
        ]

        writeManifest(manifest, to: dir.appendingPathComponent("\(hostName).json"))
    }

    // MARK: - Helpers

    private static func writeManifest(_ manifest: [String: Any], to url: URL) {
        // Create directory if needed
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // Serialize to JSON
        guard let data = try? JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys]) else {
            logger.error("Failed to serialize manifest for \(url.lastPathComponent)")
            return
        }

        // Only write if content changed (idempotent)
        if let existing = try? Data(contentsOf: url), existing == data {
            logger.debug("Manifest unchanged: \(url.lastPathComponent)")
            return
        }

        do {
            try data.write(to: url, options: .atomic)
            logger.info("Installed manifest: \(url.path)")
        } catch {
            logger.error("Failed to write manifest \(url.path): \(error.localizedDescription)")
        }
    }
}

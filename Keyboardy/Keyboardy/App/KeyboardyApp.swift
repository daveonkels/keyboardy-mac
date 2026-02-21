import SwiftUI
import SwiftData

@main
struct KeyboardyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            Text("Keyboardy")
                .frame(width: 200, height: 100)
        }
    }
}

import Foundation
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "WebAppShortcutDB")

/// A curated database of keyboard shortcuts for popular web applications.
/// These can't be discovered via Accessibility API — they're internal to the web app.
/// Matched by URL pattern when a browser is the active app.
struct WebAppShortcut {
    let actionName: String       // e.g., "Compose new email"
    let shortcut: String         // e.g., "C"
    let category: String         // e.g., "Compose", "Navigation", "Actions"
}

struct WebAppDefinition {
    let name: String             // e.g., "Gmail"
    let urlPatterns: [String]    // e.g., ["mail.google.com"]
    let shortcuts: [WebAppShortcut]
}

final class WebAppShortcutDatabase: Sendable {
    static let shared = WebAppShortcutDatabase()

    private let apps: [WebAppDefinition]

    private init() {
        self.apps = Self.buildDatabase()
    }

    // nonisolated(unsafe) needed because we initialize with a static method
    // but the data is truly immutable after init

    /// Given a URL string, find the matching web app and return its shortcuts.
    func match(url: String) -> (name: String, shortcuts: [WebAppShortcut])? {
        // Extract the host from the URL
        guard let components = URLComponents(string: url),
              let host = components.host?.lowercased() else {
            return nil
        }

        // Also consider the path for more specific matches (e.g., docs.google.com/spreadsheets)
        let path = components.path.lowercased()

        for app in apps {
            for pattern in app.urlPatterns {
                if matchesPattern(host: host, path: path, pattern: pattern) {
                    return (app.name, app.shortcuts)
                }
            }
        }
        return nil
    }

    /// Simple pattern matching: "mail.google.com" matches host,
    /// "docs.google.com/spreadsheets" matches host + path prefix
    private func matchesPattern(host: String, path: String, pattern: String) -> Bool {
        if pattern.contains("/") {
            // Pattern has a path component — match host + path prefix
            let parts = pattern.split(separator: "/", maxSplits: 1)
            let patternHost = String(parts[0])
            let patternPath = "/" + String(parts[1])
            return host.hasSuffix(patternHost) && path.hasPrefix(patternPath)
        } else {
            // Host-only pattern
            return host.hasSuffix(pattern)
        }
    }

    // MARK: - Database

    private static func buildDatabase() -> [WebAppDefinition] {
        return [
            gmail,
            fastmail,
            googleDocs,
            googleSheets,
            googleSlides,
            notion,
            github,
            linear,
            slack,
            youtube,
            figma,
        ]
    }

    // MARK: - Gmail

    private static let gmail = WebAppDefinition(
        name: "Gmail",
        urlPatterns: ["mail.google.com"],
        shortcuts: [
            // Compose & reply
            WebAppShortcut(actionName: "Compose new email", shortcut: "C", category: "Compose"),
            WebAppShortcut(actionName: "Reply", shortcut: "R", category: "Compose"),
            WebAppShortcut(actionName: "Reply all", shortcut: "A", category: "Compose"),
            WebAppShortcut(actionName: "Forward", shortcut: "F", category: "Compose"),
            WebAppShortcut(actionName: "Send email", shortcut: "⌘Return", category: "Compose"),
            WebAppShortcut(actionName: "Discard draft", shortcut: "⌘⇧D", category: "Compose"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Compose"),
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Underline", shortcut: "⌘U", category: "Formatting"),

            // Navigation
            WebAppShortcut(actionName: "Go to Inbox", shortcut: "G then I", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Starred", shortcut: "G then S", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Sent", shortcut: "G then T", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Drafts", shortcut: "G then D", category: "Navigation"),
            WebAppShortcut(actionName: "Search email", shortcut: "/", category: "Navigation"),
            WebAppShortcut(actionName: "Open conversation", shortcut: "O or Return", category: "Navigation"),
            WebAppShortcut(actionName: "Newer conversation", shortcut: "K", category: "Navigation"),
            WebAppShortcut(actionName: "Older conversation", shortcut: "J", category: "Navigation"),
            WebAppShortcut(actionName: "Back to inbox", shortcut: "U", category: "Navigation"),

            // Actions
            WebAppShortcut(actionName: "Archive", shortcut: "E", category: "Actions"),
            WebAppShortcut(actionName: "Delete", shortcut: "#", category: "Actions"),
            WebAppShortcut(actionName: "Mark as read", shortcut: "⇧I", category: "Actions"),
            WebAppShortcut(actionName: "Mark as unread", shortcut: "⇧U", category: "Actions"),
            WebAppShortcut(actionName: "Star/unstar", shortcut: "S", category: "Actions"),
            WebAppShortcut(actionName: "Mute conversation", shortcut: "M", category: "Actions"),
            WebAppShortcut(actionName: "Snooze", shortcut: "B", category: "Actions"),
            WebAppShortcut(actionName: "Select conversation", shortcut: "X", category: "Actions"),
            WebAppShortcut(actionName: "Undo last action", shortcut: "Z", category: "Actions"),
            WebAppShortcut(actionName: "Mark as important", shortcut: "+ or =", category: "Actions"),
        ]
    )

    // MARK: - Fastmail

    private static let fastmail = WebAppDefinition(
        name: "Fastmail",
        urlPatterns: ["app.fastmail.com"],
        shortcuts: [
            // Navigation
            WebAppShortcut(actionName: "Go to Inbox", shortcut: "G then I", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Drafts", shortcut: "G then D", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Sent", shortcut: "G then S", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Trash", shortcut: "G then T", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Archive", shortcut: "G then A", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Contacts", shortcut: "G then C", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Calendar", shortcut: "G then L", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Settings", shortcut: "G then E", category: "Navigation"),
            WebAppShortcut(actionName: "Search", shortcut: "/", category: "Navigation"),
            WebAppShortcut(actionName: "Focus message list", shortcut: "Escape", category: "Navigation"),

            // Reading
            WebAppShortcut(actionName: "Next message", shortcut: "J or ↓", category: "Reading"),
            WebAppShortcut(actionName: "Previous message", shortcut: "K or ↑", category: "Reading"),
            WebAppShortcut(actionName: "Open message", shortcut: "O or Return", category: "Reading"),
            WebAppShortcut(actionName: "Expand/collapse thread", shortcut: "X", category: "Reading"),

            // Compose
            WebAppShortcut(actionName: "Compose new email", shortcut: "C", category: "Compose"),
            WebAppShortcut(actionName: "Reply", shortcut: "R", category: "Compose"),
            WebAppShortcut(actionName: "Reply all", shortcut: "⇧R", category: "Compose"),
            WebAppShortcut(actionName: "Forward", shortcut: "F", category: "Compose"),
            WebAppShortcut(actionName: "Send email", shortcut: "⌘Return", category: "Compose"),
            WebAppShortcut(actionName: "Save draft", shortcut: "⌘S", category: "Compose"),

            // Actions
            WebAppShortcut(actionName: "Archive", shortcut: "Y", category: "Actions"),
            WebAppShortcut(actionName: "Delete", shortcut: "#", category: "Actions"),
            WebAppShortcut(actionName: "Mark read/unread", shortcut: "M", category: "Actions"),
            WebAppShortcut(actionName: "Star/unstar", shortcut: "S", category: "Actions"),
            WebAppShortcut(actionName: "Pin/unpin", shortcut: "P", category: "Actions"),
            WebAppShortcut(actionName: "Snooze", shortcut: "Z", category: "Actions"),
            WebAppShortcut(actionName: "Move to folder", shortcut: "V", category: "Actions"),
            WebAppShortcut(actionName: "Label", shortcut: "L", category: "Actions"),
            WebAppShortcut(actionName: "Select/deselect", shortcut: "X", category: "Actions"),
            WebAppShortcut(actionName: "Select all", shortcut: "⌘A", category: "Actions"),
            WebAppShortcut(actionName: "Undo", shortcut: "⌘Z", category: "Actions"),

            // Formatting (in compose)
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Underline", shortcut: "⌘U", category: "Formatting"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Formatting"),
            WebAppShortcut(actionName: "Bulleted list", shortcut: "⌘⇧8", category: "Formatting"),
            WebAppShortcut(actionName: "Numbered list", shortcut: "⌘⇧7", category: "Formatting"),
        ]
    )

    // MARK: - Google Docs

    private static let googleDocs = WebAppDefinition(
        name: "Google Docs",
        urlPatterns: ["docs.google.com/document"],
        shortcuts: [
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Underline", shortcut: "⌘U", category: "Formatting"),
            WebAppShortcut(actionName: "Strikethrough", shortcut: "⌘⇧X", category: "Formatting"),
            WebAppShortcut(actionName: "Heading 1", shortcut: "⌘⌥1", category: "Formatting"),
            WebAppShortcut(actionName: "Heading 2", shortcut: "⌘⌥2", category: "Formatting"),
            WebAppShortcut(actionName: "Heading 3", shortcut: "⌘⌥3", category: "Formatting"),
            WebAppShortcut(actionName: "Normal text", shortcut: "⌘⌥0", category: "Formatting"),
            WebAppShortcut(actionName: "Bulleted list", shortcut: "⌘⇧8", category: "Formatting"),
            WebAppShortcut(actionName: "Numbered list", shortcut: "⌘⇧7", category: "Formatting"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Insert"),
            WebAppShortcut(actionName: "Insert comment", shortcut: "⌘⌥M", category: "Insert"),
            WebAppShortcut(actionName: "Insert footnote", shortcut: "⌘⌥F", category: "Insert"),
            WebAppShortcut(actionName: "Find and replace", shortcut: "⌘⇧H", category: "Edit"),
            WebAppShortcut(actionName: "Word count", shortcut: "⌘⇧C", category: "Tools"),
            WebAppShortcut(actionName: "Show outline", shortcut: "⌘⌥A then ⌘⌥H", category: "View"),
        ]
    )

    // MARK: - Google Sheets

    private static let googleSheets = WebAppDefinition(
        name: "Google Sheets",
        urlPatterns: ["docs.google.com/spreadsheets"],
        shortcuts: [
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Underline", shortcut: "⌘U", category: "Formatting"),
            WebAppShortcut(actionName: "Insert row above", shortcut: "⌘⌥= (row selected)", category: "Edit"),
            WebAppShortcut(actionName: "Insert row below", shortcut: "⌘⌥= then below", category: "Edit"),
            WebAppShortcut(actionName: "Delete row", shortcut: "⌘⌥-", category: "Edit"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Insert"),
            WebAppShortcut(actionName: "Insert comment", shortcut: "⌘⌥M", category: "Insert"),
            WebAppShortcut(actionName: "Insert note", shortcut: "⇧F2", category: "Insert"),
            WebAppShortcut(actionName: "Fill down", shortcut: "⌘D", category: "Edit"),
            WebAppShortcut(actionName: "Fill right", shortcut: "⌘R", category: "Edit"),
            WebAppShortcut(actionName: "Find and replace", shortcut: "⌘⇧H", category: "Edit"),
            WebAppShortcut(actionName: "Select column", shortcut: "⌃Space", category: "Selection"),
            WebAppShortcut(actionName: "Select row", shortcut: "⇧Space", category: "Selection"),
            WebAppShortcut(actionName: "Open filter menu", shortcut: "⌘⌥R", category: "Data"),
        ]
    )

    // MARK: - Google Slides

    private static let googleSlides = WebAppDefinition(
        name: "Google Slides",
        urlPatterns: ["docs.google.com/presentation"],
        shortcuts: [
            WebAppShortcut(actionName: "New slide", shortcut: "⌘M", category: "Slides"),
            WebAppShortcut(actionName: "Duplicate slide", shortcut: "⌘D", category: "Slides"),
            WebAppShortcut(actionName: "Present from beginning", shortcut: "⌘⇧Return", category: "Present"),
            WebAppShortcut(actionName: "Present from current", shortcut: "⌘Return", category: "Present"),
            WebAppShortcut(actionName: "Insert text box", shortcut: "⌘⌥T", category: "Insert"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Insert"),
            WebAppShortcut(actionName: "Insert comment", shortcut: "⌘⌥M", category: "Insert"),
            WebAppShortcut(actionName: "Group objects", shortcut: "⌘⌥G", category: "Arrange"),
            WebAppShortcut(actionName: "Ungroup objects", shortcut: "⌘⌥⇧G", category: "Arrange"),
        ]
    )

    // MARK: - Notion

    private static let notion = WebAppDefinition(
        name: "Notion",
        urlPatterns: ["notion.so", "notion.site"],
        shortcuts: [
            WebAppShortcut(actionName: "Create new page", shortcut: "⌘N", category: "Pages"),
            WebAppShortcut(actionName: "Quick Find", shortcut: "⌘P", category: "Navigation"),
            WebAppShortcut(actionName: "Go back", shortcut: "⌘[", category: "Navigation"),
            WebAppShortcut(actionName: "Go forward", shortcut: "⌘]", category: "Navigation"),
            WebAppShortcut(actionName: "Toggle sidebar", shortcut: "⌘\\", category: "Navigation"),
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Underline", shortcut: "⌘U", category: "Formatting"),
            WebAppShortcut(actionName: "Strikethrough", shortcut: "⌘⇧S", category: "Formatting"),
            WebAppShortcut(actionName: "Code (inline)", shortcut: "⌘E", category: "Formatting"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘K", category: "Insert"),
            WebAppShortcut(actionName: "Heading 1", shortcut: "⌘⇧1", category: "Block Types"),
            WebAppShortcut(actionName: "Heading 2", shortcut: "⌘⇧2", category: "Block Types"),
            WebAppShortcut(actionName: "Heading 3", shortcut: "⌘⇧3", category: "Block Types"),
            WebAppShortcut(actionName: "To-do list", shortcut: "⌘⇧4", category: "Block Types"),
            WebAppShortcut(actionName: "Bulleted list", shortcut: "⌘⇧5", category: "Block Types"),
            WebAppShortcut(actionName: "Numbered list", shortcut: "⌘⇧6", category: "Block Types"),
            WebAppShortcut(actionName: "Toggle block", shortcut: "⌘⇧7", category: "Block Types"),
            WebAppShortcut(actionName: "Code block", shortcut: "⌘⇧8", category: "Block Types"),
            WebAppShortcut(actionName: "Turn into page", shortcut: "⌘⇧9", category: "Block Types"),
            WebAppShortcut(actionName: "Comment", shortcut: "⌘⇧M", category: "Collaboration"),
            WebAppShortcut(actionName: "Toggle comment", shortcut: "⌘⇧M", category: "Collaboration"),
            WebAppShortcut(actionName: "Duplicate block", shortcut: "⌘D", category: "Blocks"),
            WebAppShortcut(actionName: "Delete block", shortcut: "⌘⇧Delete", category: "Blocks"),
            WebAppShortcut(actionName: "Move block up", shortcut: "⌘⇧↑", category: "Blocks"),
            WebAppShortcut(actionName: "Move block down", shortcut: "⌘⇧↓", category: "Blocks"),
        ]
    )

    // MARK: - GitHub

    private static let github = WebAppDefinition(
        name: "GitHub",
        urlPatterns: ["github.com"],
        shortcuts: [
            WebAppShortcut(actionName: "Command palette", shortcut: "⌘K", category: "Navigation"),
            WebAppShortcut(actionName: "Search", shortcut: "S or /", category: "Navigation"),
            WebAppShortcut(actionName: "Go to notifications", shortcut: "G then N", category: "Navigation"),
            WebAppShortcut(actionName: "Go to dashboard", shortcut: "G then D", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Issues", shortcut: "G then I", category: "Repository"),
            WebAppShortcut(actionName: "Go to Pull Requests", shortcut: "G then P", category: "Repository"),
            WebAppShortcut(actionName: "Go to Actions", shortcut: "G then A", category: "Repository"),
            WebAppShortcut(actionName: "Go to Code", shortcut: "G then C", category: "Repository"),
            WebAppShortcut(actionName: "Focus search bar", shortcut: "/", category: "Navigation"),
            WebAppShortcut(actionName: "Open file finder", shortcut: "T", category: "Code"),
            WebAppShortcut(actionName: "Jump to line", shortcut: "L", category: "Code"),
            WebAppShortcut(actionName: "Toggle file tree", shortcut: "B", category: "Code"),
            WebAppShortcut(actionName: "Edit file", shortcut: "E", category: "Code"),
            WebAppShortcut(actionName: "Submit comment", shortcut: "⌘Return", category: "Issues/PRs"),
            WebAppShortcut(actionName: "Toggle markdown preview", shortcut: "⌘⇧P", category: "Issues/PRs"),
            WebAppShortcut(actionName: "Quote reply", shortcut: "R", category: "Issues/PRs"),
        ]
    )

    // MARK: - Linear

    private static let linear = WebAppDefinition(
        name: "Linear",
        urlPatterns: ["linear.app"],
        shortcuts: [
            WebAppShortcut(actionName: "Create new issue", shortcut: "C", category: "Issues"),
            WebAppShortcut(actionName: "Command menu", shortcut: "⌘K", category: "Navigation"),
            WebAppShortcut(actionName: "Search", shortcut: "/", category: "Navigation"),
            WebAppShortcut(actionName: "Go to My Issues", shortcut: "G then M", category: "Navigation"),
            WebAppShortcut(actionName: "Go to Inbox", shortcut: "G then I", category: "Navigation"),
            WebAppShortcut(actionName: "Assign to me", shortcut: "I", category: "Actions"),
            WebAppShortcut(actionName: "Set status", shortcut: "S", category: "Actions"),
            WebAppShortcut(actionName: "Set priority", shortcut: "P", category: "Actions"),
            WebAppShortcut(actionName: "Set label", shortcut: "L", category: "Actions"),
            WebAppShortcut(actionName: "Set project", shortcut: "⇧P", category: "Actions"),
            WebAppShortcut(actionName: "Set cycle", shortcut: "⇧C", category: "Actions"),
            WebAppShortcut(actionName: "Copy issue URL", shortcut: "⌘⇧C", category: "Actions"),
        ]
    )

    // MARK: - Slack

    private static let slack = WebAppDefinition(
        name: "Slack (Web)",
        urlPatterns: ["app.slack.com"],
        shortcuts: [
            WebAppShortcut(actionName: "Quick Switcher", shortcut: "⌘K", category: "Navigation"),
            WebAppShortcut(actionName: "Search", shortcut: "⌘G", category: "Navigation"),
            WebAppShortcut(actionName: "Jump to a conversation", shortcut: "⌘K", category: "Navigation"),
            WebAppShortcut(actionName: "Toggle sidebar", shortcut: "⌘⇧D", category: "Navigation"),
            WebAppShortcut(actionName: "Open All DMs", shortcut: "⌘⇧K", category: "Navigation"),
            WebAppShortcut(actionName: "Open Threads", shortcut: "⌘⇧T", category: "Navigation"),
            WebAppShortcut(actionName: "Compose new message", shortcut: "⌘N", category: "Messages"),
            WebAppShortcut(actionName: "Edit last message", shortcut: "↑ (in empty input)", category: "Messages"),
            WebAppShortcut(actionName: "Bold", shortcut: "⌘B", category: "Formatting"),
            WebAppShortcut(actionName: "Italic", shortcut: "⌘I", category: "Formatting"),
            WebAppShortcut(actionName: "Strikethrough", shortcut: "⌘⇧X", category: "Formatting"),
            WebAppShortcut(actionName: "Code block", shortcut: "⌘⇧C", category: "Formatting"),
            WebAppShortcut(actionName: "Insert link", shortcut: "⌘⇧U", category: "Formatting"),
            WebAppShortcut(actionName: "Add emoji reaction", shortcut: "⌘⇧\\", category: "Actions"),
            WebAppShortcut(actionName: "Upload file", shortcut: "⌘U", category: "Actions"),
        ]
    )

    // MARK: - YouTube

    private static let youtube = WebAppDefinition(
        name: "YouTube",
        urlPatterns: ["youtube.com", "youtu.be"],
        shortcuts: [
            WebAppShortcut(actionName: "Play / Pause", shortcut: "K or Space", category: "Playback"),
            WebAppShortcut(actionName: "Rewind 5 seconds", shortcut: "←", category: "Playback"),
            WebAppShortcut(actionName: "Forward 5 seconds", shortcut: "→", category: "Playback"),
            WebAppShortcut(actionName: "Rewind 10 seconds", shortcut: "J", category: "Playback"),
            WebAppShortcut(actionName: "Forward 10 seconds", shortcut: "L", category: "Playback"),
            WebAppShortcut(actionName: "Full screen", shortcut: "F", category: "Playback"),
            WebAppShortcut(actionName: "Theater mode", shortcut: "T", category: "Playback"),
            WebAppShortcut(actionName: "Mute / Unmute", shortcut: "M", category: "Playback"),
            WebAppShortcut(actionName: "Toggle captions", shortcut: "C", category: "Playback"),
            WebAppShortcut(actionName: "Increase speed", shortcut: "⇧>", category: "Playback"),
            WebAppShortcut(actionName: "Decrease speed", shortcut: "⇧<", category: "Playback"),
            WebAppShortcut(actionName: "Previous frame", shortcut: ", (paused)", category: "Playback"),
            WebAppShortcut(actionName: "Next frame", shortcut: ". (paused)", category: "Playback"),
            WebAppShortcut(actionName: "Jump to 10%", shortcut: "1", category: "Seek"),
            WebAppShortcut(actionName: "Jump to 50%", shortcut: "5", category: "Seek"),
            WebAppShortcut(actionName: "Jump to 90%", shortcut: "9", category: "Seek"),
            WebAppShortcut(actionName: "Search", shortcut: "/", category: "Navigation"),
        ]
    )

    // MARK: - Figma

    private static let figma = WebAppDefinition(
        name: "Figma",
        urlPatterns: ["figma.com/design", "figma.com/file", "figma.com/board"],
        shortcuts: [
            WebAppShortcut(actionName: "Quick Actions", shortcut: "⌘/ or ⌘P", category: "Navigation"),
            WebAppShortcut(actionName: "Move tool", shortcut: "V", category: "Tools"),
            WebAppShortcut(actionName: "Frame tool", shortcut: "F", category: "Tools"),
            WebAppShortcut(actionName: "Rectangle", shortcut: "R", category: "Tools"),
            WebAppShortcut(actionName: "Ellipse", shortcut: "O", category: "Tools"),
            WebAppShortcut(actionName: "Line", shortcut: "L", category: "Tools"),
            WebAppShortcut(actionName: "Pen", shortcut: "P", category: "Tools"),
            WebAppShortcut(actionName: "Text", shortcut: "T", category: "Tools"),
            WebAppShortcut(actionName: "Hand tool", shortcut: "H or Space (hold)", category: "Tools"),
            WebAppShortcut(actionName: "Zoom tool", shortcut: "Z", category: "Tools"),
            WebAppShortcut(actionName: "Scale", shortcut: "K", category: "Transform"),
            WebAppShortcut(actionName: "Group selection", shortcut: "⌘G", category: "Layers"),
            WebAppShortcut(actionName: "Ungroup", shortcut: "⌘⇧G", category: "Layers"),
            WebAppShortcut(actionName: "Create component", shortcut: "⌘⌥K", category: "Components"),
            WebAppShortcut(actionName: "Detach instance", shortcut: "⌘⌥B", category: "Components"),
            WebAppShortcut(actionName: "Toggle layers panel", shortcut: "⌘⌥\\", category: "View"),
            WebAppShortcut(actionName: "Zoom to fit", shortcut: "⌘1 or ⇧1", category: "View"),
            WebAppShortcut(actionName: "Zoom to selection", shortcut: "⇧2", category: "View"),
            WebAppShortcut(actionName: "Zoom to 100%", shortcut: "⌘0", category: "View"),
            WebAppShortcut(actionName: "Auto layout", shortcut: "⇧A", category: "Layout"),
            WebAppShortcut(actionName: "Align left", shortcut: "⌥A", category: "Layout"),
            WebAppShortcut(actionName: "Align center", shortcut: "⌥H", category: "Layout"),
            WebAppShortcut(actionName: "Align right", shortcut: "⌥D", category: "Layout"),
        ]
    )
}

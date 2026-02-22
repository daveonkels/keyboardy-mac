import Foundation
import os

private let logger = Logger(subsystem: "com.keyboardy.spike", category: "WebElementMatcher")

/// Matches AX element labels against WebAppShortcutDatabase entries using fuzzy matching
/// with confidence scoring.
@MainActor
final class WebElementMatcher {
    struct MatchResult {
        let shortcut: WebAppShortcut
        let confidence: Double
    }

    private static let minimumConfidence: Double = 0.6

    /// Labels too generic to be useful — skip these to avoid false positives.
    private static let genericLabels: Set<String> = [
        "close", "ok", "cancel", "menu", "more", "options",
        "settings", "back", "done", "submit", "save", "open",
        "home", "profile",
    ]

    /// Labels longer than this are likely page content (email subjects, article text),
    /// not actionable UI element labels like "Compose" or "Reply all".
    private static let maximumLabelLength: Int = 50

    /// Match a label against a web app's shortcuts. Returns the best match above threshold, or nil.
    func match(_ label: String, in shortcuts: [WebAppShortcut]) -> MatchResult? {
        let normalizedLabel = label.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Filter out too-short, too-long, or generic labels
        guard normalizedLabel.count >= 2 else { return nil }
        guard normalizedLabel.count <= Self.maximumLabelLength else { return nil }
        guard !normalizedLabel.contains("\n") else { return nil }
        guard !Self.genericLabels.contains(normalizedLabel) else { return nil }

        var bestMatch: MatchResult?

        for shortcut in shortcuts {
            let actionName = shortcut.actionName.lowercased()
            let confidence = computeConfidence(label: normalizedLabel, actionName: actionName)

            if confidence >= Self.minimumConfidence {
                if bestMatch == nil || confidence > bestMatch!.confidence {
                    bestMatch = MatchResult(shortcut: shortcut, confidence: confidence)
                }
            }
        }

        return bestMatch
    }

    // MARK: - Private

    private func computeConfidence(label: String, actionName: String) -> Double {
        // 1. Exact match (1.0)
        if label == actionName {
            return 1.0
        }

        // 2. Action name contained in label (0.8) — e.g., label="compose new email" contains action="compose"
        //    The full action name must appear in the label.
        if actionName.count >= 3 && label.contains(actionName) {
            return 0.8
        }

        // 3. Label is a leading prefix of the action name (0.8) — e.g., label="compose" matches action="compose new email"
        //    Must start at the beginning of the action name to avoid "inbox" matching "remove inbox label".
        if label.count >= 3 && actionName.hasPrefix(label) {
            return 0.8
        }

        let actionWords = actionName.split(separator: " ").map(String.init)
        let labelWords = label.split(separator: " ").map(String.init)

        // 4. First-word match (0.7) — single-word label matches the first word of a multi-word action
        if labelWords.count == 1, actionWords.count > 1,
           actionWords[0] == labelWords[0] {
            return 0.7
        }
        if actionWords.count == 1, labelWords.count > 1,
           labelWords[0] == actionWords[0] {
            return 0.7
        }

        // 5. Word overlap (0.6) — significant words overlap ≥50% of action words
        //    Require the label to also have ≥50% of its significant words matched (bidirectional)
        //    to avoid a single shared word from matching.
        let significantActionWords = Set(actionWords.filter { $0.count >= 3 })
        let significantLabelWords = Set(labelWords.filter { $0.count >= 3 })

        if !significantActionWords.isEmpty && !significantLabelWords.isEmpty {
            let overlap = significantActionWords.intersection(significantLabelWords)
            let actionOverlap = Double(overlap.count) / Double(significantActionWords.count)
            let labelOverlap = Double(overlap.count) / Double(significantLabelWords.count)
            if actionOverlap >= 0.5 && labelOverlap >= 0.5 {
                return 0.6
            }
        }

        return 0.0
    }
}

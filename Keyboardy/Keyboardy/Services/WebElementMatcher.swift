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
    ]

    /// Match a label against a web app's shortcuts. Returns the best match above threshold, or nil.
    func match(_ label: String, in shortcuts: [WebAppShortcut]) -> MatchResult? {
        let normalizedLabel = label.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Filter out too-short or generic labels
        guard normalizedLabel.count >= 2 else { return nil }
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

        // 2. Contains match (0.8) — label in actionName or actionName in label, min 3 chars
        if label.count >= 3 && actionName.contains(label) {
            return 0.8
        }
        if actionName.count >= 3 && label.contains(actionName) {
            return 0.8
        }

        // 3. First-word prefix (0.7) — single-word action matches start of label
        let actionWords = actionName.split(separator: " ").map(String.init)
        let labelWords = label.split(separator: " ").map(String.init)

        if actionWords.count == 1, labelWords.count > 1,
           labelWords[0] == actionWords[0] {
            return 0.7
        }
        if labelWords.count == 1, actionWords.count > 1,
           actionWords[0] == labelWords[0] {
            return 0.7
        }

        // 4. Word overlap (0.6) — significant words overlap ≥50% of action words
        let significantActionWords = Set(actionWords.filter { $0.count >= 3 })
        let significantLabelWords = Set(labelWords.filter { $0.count >= 3 })

        if !significantActionWords.isEmpty {
            let overlap = significantActionWords.intersection(significantLabelWords)
            let overlapRatio = Double(overlap.count) / Double(significantActionWords.count)
            if overlapRatio >= 0.5 {
                return 0.6
            }
        }

        return 0.0
    }
}

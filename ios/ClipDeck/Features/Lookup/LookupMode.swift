import Foundation

nonisolated enum LookupMode {
    static let key = "player.lookupMode"
}

/// Whether a lookup paused the video, so ✕ knows if it may resume it.
nonisolated struct LookupPauseRules: Equatable {
    private(set) var pausedByLookup = false

    mutating func lookupMade(isPlaying: Bool) -> Bool {
        if isPlaying { pausedByLookup = true }
        return isPlaying
    }

    /// Closing for playback the user started ignores the answer: the video is already playing.
    mutating func closed() -> Bool {
        defer { pausedByLookup = false }
        return pausedByLookup
    }
}

nonisolated enum LookupText {
    /// An offset inside a character (half of a surrogate pair) gives that whole character.
    static func index(utf16Offset offset: Int, in text: String) -> String.Index? {
        guard offset >= 0, offset < text.utf16.count else { return nil }
        return text.rangeOfComposedCharacterSequence(at: String.Index(utf16Offset: offset, in: text)).lowerBound
    }

    static func selectedText(in text: String, range: NSRange) -> String? {
        guard range.length > 0, let selected = Range(range, in: text) else { return nil }
        let trimmed = text[selected].trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct SelectableTextLookup {
    let onTap: (String.Index) -> Void
    let onSelect: (String) -> Void
}

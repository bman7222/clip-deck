import Foundation

/// Lookup Mode's stored settings (the standard defaults): one shared by the player's three toggles, and Make a Card's own.
nonisolated enum LookupMode {
    static let key = "player.lookupMode"
    static let editorKey = "cardEditor.lookupMode"
}

/// Whether a lookup paused the video, so ✕ knows if it may resume it. Only a lookup made while the video was playing
/// sets it; a video the user had paused stays paused when the popup closes.
nonisolated struct LookupPauseRules: Equatable {
    private(set) var pausedByLookup = false

    /// A lookup is about to show. Returns true when the video is playing and must be paused now.
    mutating func lookupMade(isPlaying: Bool) -> Bool {
        if isPlaying { pausedByLookup = true }
        return isPlaying
    }

    /// The popup closed. Returns true when the lookup paused the video, which ✕ resumes. Closing for playback the user
    /// started ignores the answer: the video is already playing.
    mutating func closed() -> Bool {
        defer { pausedByLookup = false }
        return pausedByLookup
    }
}

/// Pure mapping between what a `UITextView` reports (UTF-16 offsets and ranges) and the Swift string the engine reads.
nonisolated enum LookupText {
    /// The character that holds UTF-16 `offset`, or nil when the offset is outside the text. An offset inside a
    /// character (half of a surrogate pair) gives that whole character.
    static func index(utf16Offset offset: Int, in text: String) -> String.Index? {
        guard offset >= 0, offset < text.utf16.count else { return nil }
        return text.rangeOfComposedCharacterSequence(at: String.Index(utf16Offset: offset, in: text)).lowerBound
    }

    /// The selected text, trimmed; nil when nothing (or only white space) is selected or the range isn't inside the text.
    static func selectedText(in text: String, range: NSRange) -> String? {
        guard range.length > 0, let selected = Range(range, in: text) else { return nil }
        let trimmed = text[selected].trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// What a `SelectableText` does with a tap or a selection while Lookup Mode is on.
struct SelectableTextLookup {
    /// A single tap on the character at this index of the text.
    let onTap: (String.Index) -> Void
    /// The selected text changed to this (never empty).
    let onSelect: (String) -> Void
}

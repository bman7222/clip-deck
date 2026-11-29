import Foundation
import Testing
@testable import ClipDeck

/// T-030a: the "paused by lookup" rules, and the mapping from a text view's UTF-16 offsets and ranges to the string the engine reads.
struct LookupModeTests {
    // MARK: Paused by lookup

    @Test func aLookupWhilePlayingPausesAndRemembersIt() {
        var rules = LookupPauseRules()
        let pauses = rules.lookupMade(isPlaying: true)
        #expect(pauses)
        #expect(rules.pausedByLookup)
        let resumes = rules.closed()
        #expect(resumes, "✕ resumes what the lookup paused")
        #expect(!rules.pausedByLookup)
    }

    @Test func aLookupWhilePausedPausesNothingAndCloseLeavesItPaused() {
        var rules = LookupPauseRules()
        let pauses = rules.lookupMade(isPlaying: false)
        #expect(!pauses)
        #expect(!rules.pausedByLookup)
        let resumes = rules.closed()
        #expect(!resumes, "the user had paused it, so ✕ doesn't resume")
    }

    @Test func aSecondLookupKeepsTheFirstOnesPause() {
        var rules = LookupPauseRules()
        _ = rules.lookupMade(isPlaying: true)
        let pausesAgain = rules.lookupMade(isPlaying: false)
        #expect(!pausesAgain, "the video is already paused by the first lookup")
        #expect(rules.pausedByLookup)
        let resumes = rules.closed()
        #expect(resumes)
    }

    @Test func closingTwiceResumesOnce() {
        var rules = LookupPauseRules()
        _ = rules.lookupMade(isPlaying: true)
        let first = rules.closed()
        let second = rules.closed()
        #expect(first)
        #expect(!second)
    }

    @Test func aLookupAfterAClosedOneStartsFresh() {
        var rules = LookupPauseRules()
        _ = rules.lookupMade(isPlaying: true)
        _ = rules.closed()
        let pauses = rules.lookupMade(isPlaying: false)
        #expect(!pauses, "the user paused it after the popup closed")
        let resumes = rules.closed()
        #expect(!resumes)
    }

    // MARK: Character index

    @Test func anOffsetGivesTheCharacterAtThatPlace() throws {
        let text = "元気ですか"
        let index = try #require(LookupText.index(utf16Offset: 1, in: text))
        #expect(text[index] == "気")
        #expect(text.distance(from: text.startIndex, to: index) == 1)
    }

    @Test func theFirstAndLastCharactersAreReachable() throws {
        let text = "元気ですか"
        #expect(LookupText.index(utf16Offset: 0, in: text) == text.startIndex)
        let last = try #require(LookupText.index(utf16Offset: 4, in: text))
        #expect(text[last] == "か")
    }

    @Test func anOffsetOutsideTheTextGivesNothing() {
        #expect(LookupText.index(utf16Offset: -1, in: "元気") == nil)
        #expect(LookupText.index(utf16Offset: 2, in: "元気") == nil, "past the last character")
        #expect(LookupText.index(utf16Offset: 0, in: "") == nil)
    }

    @Test func anOffsetCountsUTF16UnitsNotCharacters() throws {
        let text = "a👍b"
        let thumb = try #require(LookupText.index(utf16Offset: 1, in: text))
        #expect(text[thumb] == "👍")
        let inside = try #require(LookupText.index(utf16Offset: 2, in: text))
        #expect(inside == thumb, "half of a surrogate pair is still the thumb")
        let after = try #require(LookupText.index(utf16Offset: 3, in: text))
        #expect(text[after] == "b")
        #expect(LookupText.index(utf16Offset: 4, in: text) == nil)
    }

    // MARK: Selected text

    @Test func aSelectionGivesItsText() {
        #expect(LookupText.selectedText(in: "元気ですか", range: NSRange(location: 0, length: 2)) == "元気")
        #expect(LookupText.selectedText(in: "a👍b", range: NSRange(location: 1, length: 2)) == "👍")
    }

    @Test func anEmptyOrWhiteSpaceSelectionGivesNothing() {
        #expect(LookupText.selectedText(in: "元気 です", range: NSRange(location: 1, length: 0)) == nil)
        #expect(LookupText.selectedText(in: "元気 です", range: NSRange(location: 2, length: 1)) == nil)
    }

    @Test func aSelectionIsTrimmed() {
        #expect(LookupText.selectedText(in: "元気 です", range: NSRange(location: 1, length: 3)) == "気 で")
        #expect(LookupText.selectedText(in: "元気 です", range: NSRange(location: 2, length: 3)) == "です")
    }

    @Test func aRangeOutsideTheTextGivesNothing() {
        #expect(LookupText.selectedText(in: "元気", range: NSRange(location: 1, length: 5)) == nil)
        #expect(LookupText.selectedText(in: "元気", range: NSRange(location: NSNotFound, length: 0)) == nil)
    }
}

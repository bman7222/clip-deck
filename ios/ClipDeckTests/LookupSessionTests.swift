import Foundation
import Testing
@testable import ClipDeck

/// T-031: the popup state the player and Make a Card share: opening, the newest lookup winning, closing, the highlight.
@MainActor
struct LookupSessionTests {
    func entries(in text: String, matching length: Int) -> LookupPopupState {
        let end = text.index(text.startIndex, offsetBy: length)
        return .entries(LookupResult(range: text.startIndex..<end, entries: []))
    }

    /// Waits (up to 2 s) until the popup is something other than `.loading`.
    func settled(_ session: LookupSession) async {
        for _ in 0..<200 where session.popup == nil || session.popup == .loading {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func aLookupShowsLoadingThenTheAnswer() async {
        let session = LookupSession()
        session.start { .noEntries("x") }
        #expect(session.popup == .loading)
        await settled(session)
        #expect(session.popup == .noEntries("x"))
    }

    @Test func aNewerLookupBeatsASlowerOlderOne() async {
        let session = LookupSession()
        session.start {
            try? await Task.sleep(for: .milliseconds(300))
            return .noEntries("old")
        }
        session.start { .noEntries("new") }
        await settled(session)
        try? await Task.sleep(for: .milliseconds(400))
        #expect(session.popup == .noEntries("new"))
    }

    @Test func closingClearsThePopupAndALateAnswerDoesNotReopenIt() async {
        let session = LookupSession()
        session.start {
            try? await Task.sleep(for: .milliseconds(100))
            return .noEntries("late")
        }
        session.close()
        try? await Task.sleep(for: .milliseconds(300))
        #expect(session.popup == nil)
        #expect(session.highlight == nil)
    }

    @Test func aTapHighlightsTheMatchWhileTheLineIsCurrent() async {
        let session = LookupSession()
        let line = "元気ですか"
        let answer = entries(in: line, matching: 2)
        session.start(highlightingIn: line) { answer }
        await settled(session)
        #expect(session.highlight == NSRange(location: 0, length: 2))
    }

    @Test func noHighlightWhenTheLineChangedOrForASelection() async {
        let line = "元気ですか"
        let answer = entries(in: line, matching: 2)
        let moved = LookupSession()
        moved.start(highlightingIn: line, isCurrent: { false }) { answer }
        await settled(moved)
        #expect(moved.highlight == nil)

        let selected = LookupSession()
        selected.start { answer }
        await settled(selected)
        #expect(selected.highlight == nil)
    }
}

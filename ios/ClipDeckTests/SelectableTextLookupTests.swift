import Foundation
import Testing
import UIKit
@testable import ClipDeck

/// T-030a tester: `SelectableText.Coordinator` on a text view set up in `makeUIView`'s order.
@MainActor
struct SelectableTextLookupTests {
    private func makeView(_ coordinator: SelectableText.Coordinator) -> (view: UITextView, doubleTapsAtInstall: [UIGestureRecognizer]) {
        let view = UITextView()
        view.delegate = coordinator
        coordinator.installTap(on: view)
        let doubleTaps = (view.gestureRecognizers ?? []).filter { ($0 as? UITapGestureRecognizer)?.numberOfTapsRequired == 2 }
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        return (view, doubleTaps)
    }

    @Test func theSingleTapWaitsForADoubleTapTheTextViewStillHas() throws {
        let coordinator = SelectableText.Coordinator()
        let (view, doubleTaps) = makeView(coordinator)
        let installed = view.gestureRecognizers ?? []
        let names = installed.map { "\(type(of: $0)) taps \(($0 as? UITapGestureRecognizer)?.numberOfTapsRequired ?? 0)" }
        #expect(!doubleTaps.isEmpty, "installTap saw no double-tap recognizer, so require(toFail:) was never set: \(names)")
        #expect(doubleTaps.contains { recognizer in installed.contains { $0 === recognizer } },
                "the double-tap the single tap waits for is no longer on the configured text view: \(names)")
        let tap = try #require(coordinator.tap)
        #expect(installed.contains { $0 === tap })
    }

    @Test func aSelectionReportsItsTextButApplyingTheTextDoesNot() {
        let coordinator = SelectableText.Coordinator()
        let (view, _) = makeView(coordinator)
        var selections: [String] = []
        coordinator.lookup = SelectableTextLookup(onTap: { _ in }, onSelect: { selections.append($0) })
        view.text = "元気ですか"

        coordinator.isApplying = true
        view.selectedRange = NSRange(location: 0, length: 2)
        coordinator.textViewDidChangeSelection(view)
        #expect(selections.isEmpty)

        coordinator.isApplying = false
        view.selectedRange = NSRange(location: 2, length: 2)
        coordinator.textViewDidChangeSelection(view)
        #expect(selections.last == "です")

        coordinator.lookup = nil
        view.selectedRange = NSRange(location: 0, length: 5)
        coordinator.textViewDidChangeSelection(view)
        #expect(selections.last == "です", "Lookup Mode off reports nothing")
    }
}

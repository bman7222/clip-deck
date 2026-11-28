import Foundation
import Observation

/// The popup and the highlight of one place that looks words up (the player, Make a Card), and the one lookup still running.
@Observable
final class LookupSession {
    /// The dictionary popup; nil while it is closed.
    private(set) var popup: LookupPopupState?
    /// The matched word in the line that was tapped (UTF-16).
    var highlight: NSRange?
    @ObservationIgnored private var task: Task<Void, Never>?

    /// Opens the popup (or keeps its old content until the answer comes) and shows `query`'s answer. A newer lookup cancels
    /// the one still running. A tap passes the line as `text`; the match is highlighted in it while `isCurrent` still holds.
    func start(highlightingIn text: String? = nil, isCurrent: @escaping () -> Bool = { true }, _ query: @escaping () async -> LookupPopupState) {
        task?.cancel()
        highlight = nil
        if popup == nil { popup = .loading }
        task = Task {
            let state = await query()
            guard !Task.isCancelled else { return }
            popup = state
            if let text, isCurrent(), case .entries(let result) = state {
                highlight = NSRange(result.range, in: text)
            }
        }
    }

    func close() {
        task?.cancel()
        task = nil
        popup = nil
        highlight = nil
    }

    /// Lookup Mode's handlers for the line `text`: a tap scans the line at that word, a selection looks up exactly what is
    /// selected. `willStart` runs first on every lookup (the player pauses there).
    func handlers(
        for text: String, dictionaries: DictionaryManagerModel, isCurrent: @escaping () -> Bool = { true },
        willStart: @escaping () -> Void = {}
    ) -> SelectableTextLookup {
        SelectableTextLookup(
            onTap: { [self] index in
                willStart()
                start(highlightingIn: text, isCurrent: isCurrent) { await LookupPopupState.resolve(scan: text, at: index, with: dictionaries) }
            },
            onSelect: { [self] selected in
                willStart()
                start { await LookupPopupState.resolve(exact: selected, with: dictionaries) }
            })
    }
}

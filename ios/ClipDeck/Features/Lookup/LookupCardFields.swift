import Foundation

/// What "Use for a card" puts in the editor's Word and Definition fields, from the popup's top entry.
nonisolated enum LookupCardFields {
    /// The top entry's expression, which is already the dictionary form.
    static func word(_ result: LookupResult) -> String {
        result.entries.first?.expression ?? ""
    }

    /// The senses of the first dictionary (in priority order) that has any for the top entry, as "1. …" lines, one per
    /// definition. Empty when no dictionary has one.
    static func definition(_ result: LookupResult) -> String {
        for section in result.entries.first?.sections ?? [] {
            let senses = section.definitions.map { GlossaryHTML.plainText($0.glossary) }.filter { !$0.isEmpty }
            if !senses.isEmpty {
                return senses.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
            }
        }
        return ""
    }
}

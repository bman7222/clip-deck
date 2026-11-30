import Foundation
import SwiftData
import Testing
@testable import ClipDeck

@MainActor
struct CardEditTests {
    private func makeCard(_ status: CardStatus) -> PendingCard {
        let card = PendingCard(
            id: UUID(), showName: "Show", episodeTitle: "Ep 1", startMs: 0, endMs: 1_000,
            fields: [CardField.sentence.rawValue: "元気ですか", CardField.word.rawValue: "元気", CardField.source.rawValue: "Show Ep 1"],
            audioFileName: nil, imageFileName: nil
        )
        card.status = status
        return card
    }

    @Test func trimsAndDropsEmptyFieldsAndKeepsTheRest() {
        let card = makeCard(.pending)
        let changed = card.applyEdit([.word: "  元気だ \n", .definition: "   ", .sentence: "お元気ですか"])
        #expect(changed)
        #expect(card.fields[CardField.word.rawValue] == "元気だ")
        #expect(card.fields[CardField.sentence.rawValue] == "お元気ですか")
        #expect(card.fields[CardField.definition.rawValue] == nil)
        #expect(card.fields[CardField.source.rawValue] == "Show Ep 1")
        #expect(card.status == .pending)
    }

    @Test func emptyingAFieldRemovesIt() {
        let card = makeCard(.pending)
        card.applyEdit([.word: ""])
        #expect(card.fields[CardField.word.rawValue] == nil)
    }

    @Test(arguments: [CardStatus.failed, CardStatus.duplicate])
    func failedOrDuplicateGoesBackToWaiting(status: CardStatus) {
        let card = makeCard(status)
        card.lastError = "cannot create note because it is a duplicate"
        card.applyEdit([.word: "新しい"])
        #expect(card.status == .pending)
        #expect(card.lastError == nil)
    }

    @Test func syncedCardIsRefused() {
        let card = makeCard(.synced)
        let changed = card.applyEdit([.word: "新しい"])
        #expect(!changed)
        #expect(card.fields[CardField.word.rawValue] == "元気")
        #expect(card.status == .synced)
    }
}

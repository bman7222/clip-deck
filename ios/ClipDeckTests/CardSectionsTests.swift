import Foundation
import Testing
@testable import ClipDeck

@MainActor
struct CardSectionsTests {
    private func makeCard(_ name: String, _ status: CardStatus, age: TimeInterval) -> PendingCard {
        let card = PendingCard(
            id: UUID(), showName: "Show", episodeTitle: "Ep 1", startMs: 0, endMs: 1_000,
            fields: [CardField.sentence.rawValue: name], audioFileName: nil, imageFileName: nil
        )
        card.status = status
        card.createdAt = Date(timeIntervalSince1970: 1_000_000 - age)
        return card
    }

    private func names(_ cards: [PendingCard]) -> [String?] {
        cards.map { $0.fields[CardField.sentence.rawValue] }
    }

    @Test func onlySyncedCardsGoToTheSyncedSectionAndBothAreNewestFirst() {
        let cards = [
            makeCard("synced-old", .synced, age: 50),
            makeCard("waiting-old", .pending, age: 40),
            makeCard("duplicate", .duplicate, age: 30),
            makeCard("synced-new", .synced, age: 20),
            makeCard("failed", .failed, age: 10),
            makeCard("waiting-new", .pending, age: 0),
        ]
        let sections = CardSections(cards)
        #expect(names(sections.unsynced) == ["waiting-new", "failed", "duplicate", "waiting-old"])
        #expect(names(sections.synced) == ["synced-new", "synced-old"])
    }

    @Test func emptyAndSingleStatusInputs() {
        #expect(CardSections([]).unsynced.isEmpty && CardSections([]).synced.isEmpty)
        let onlySynced = CardSections([makeCard("a", .synced, age: 0)])
        #expect(onlySynced.unsynced.isEmpty && onlySynced.synced.count == 1)
    }
}

import Foundation
import Testing
@testable import ClipDeck

/// `LookupCardFields` and `GlossaryHTML.plainText`: the Word and Definition text "Use for a card" puts in the editor.
struct LookupCardFieldsTests {
    func structured(_ json: String) -> GlossaryItem { .structured(Data(json.utf8)) }

    func definition(_ items: [GlossaryItem]) -> LookupDefinition { LookupDefinition(tags: [], termTags: [], glossary: items) }

    func section(_ title: String, _ definitions: [LookupDefinition]) -> LookupSection {
        LookupSection(dictionaryID: 1, dictionaryTitle: title, definitions: definitions)
    }

    func result(_ sections: [LookupSection], expression: String = "食べる") -> LookupResult {
        let text = expression
        let entry = LookupEntry(expression: expression, reading: "", reasons: [], matchLength: text.count, frequencies: [], sections: sections)
        return LookupResult(range: text.startIndex..<text.endIndex, entries: [entry])
    }

    @Test func plainStringsAreJoinedWithSemicolons() {
        #expect(GlossaryHTML.plainText([.text("healthy"), .text("energetic")]) == "healthy; energetic")
    }

    @Test func rubyReadingsAreDropped() {
        let ruby = structured(#"{"tag":"ruby","content":["漢字",{"tag":"rp","content":"("},{"tag":"rt","content":"かんじ"},{"tag":"rp","content":")"}]}"#)
        #expect(GlossaryHTML.plainText([ruby]) == "漢字")
    }

    @Test func listItemsAreJoinedWithSemicolons() {
        let list = structured(#"{"tag":"ul","content":[{"tag":"li","content":"to eat"},{"tag":"li","content":["to ",{"tag":"span","content":"live on"}]}]}"#)
        #expect(GlossaryHTML.plainText([list]) == "to eat; to live on")
    }

    @Test func tagsKeepTheirTextAndImagesAndStylesAreLeftOut() {
        let item = structured(
            #"{"tag":"div","style":{"fontWeight":"bold"},"content":[{"tag":"a","href":"https://example.com","content":"see"},"#
            + #"{"tag":"img","path":"x.png"},{"tag":"style","content":"p{}"},{"tag":"span","content":" this"}]}"#)
        #expect(GlossaryHTML.plainText([item]) == "see this")
    }

    @Test func textAndStructuredItemsKeepTheirOrderAndWhiteSpaceIsCollapsed() {
        let item = structured(#"{"tag":"div","content":"  b \n  c "}"#)
        #expect(GlossaryHTML.plainText([.text("a"), item, .text("")]) == "a; b c")
    }

    @Test func aGlossaryWithNoTextIsEmpty() {
        #expect(GlossaryHTML.plainText([]) == "")
        #expect(GlossaryHTML.plainText([structured(#"{"tag":"img","path":"x.png"}"#)]) == "")
    }

    @Test func wordIsTheTopEntrysExpression() {
        #expect(LookupCardFields.word(result([], expression: "食べる")) == "食べる")
    }

    @Test func aSingleDefinitionIsStillNumbered() {
        let out = LookupCardFields.definition(result([section("A", [definition([.text("to eat")])])]))
        #expect(out == "1. to eat")
    }

    @Test func severalDefinitionsAreNumberedOnePerLine() {
        let out = LookupCardFields.definition(result([section("A", [
            definition([.text("to eat"), .text("to live on")]),
            definition([structured(#"{"tag":"ruby","content":["食",{"tag":"rt","content":"しょく"}]}"#)]),
            definition([.text("to receive")]),
        ])]))
        #expect(out == "1. to eat; to live on\n2. 食\n3. to receive")
    }

    @Test func aDefinitionWithNoTextIsSkippedAndTheRestStayNumbered() {
        let out = LookupCardFields.definition(result([section("A", [definition([]), definition([.text("to eat")])])]))
        #expect(out == "1. to eat")
    }

    @Test func aDictionaryWithNothingToSayIsSkippedForTheNextOne() {
        let out = LookupCardFields.definition(result([
            section("First", [definition([structured(#"{"tag":"img","path":"x.png"}"#)])]),
            section("Second", [definition([.text("to eat")])]),
        ]))
        #expect(out == "1. to eat")
    }

    @Test func onlyTheFirstDictionaryWithSensesIsUsed() {
        let out = LookupCardFields.definition(result([
            section("First", [definition([.text("to eat")])]),
            section("Second", [definition([.text("to dine")])]),
        ]))
        #expect(out == "1. to eat")
    }

    @Test func noDefinitionsGiveAnEmptyField() {
        #expect(LookupCardFields.definition(result([])) == "")
        #expect(LookupCardFields.definition(result([section("A", [])])) == "")
    }
}

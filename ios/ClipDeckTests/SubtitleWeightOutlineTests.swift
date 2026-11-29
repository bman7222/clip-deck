import Foundation
import Testing
import UIKit
@testable import ClipDeck

/// T-043: weight from Regular to Heavy, outline width and colour, and the background panel.
@MainActor
struct SubtitleWeightOutlineTests {
    // MARK: Defaults

    @Test func defaultsAreTodaysLook() {
        let style = SubtitleStyle.default
        #expect(style.weight == .bold)
        #expect(style.bold)
        #expect(style.outlineWidth == 3)
        #expect(style.outlineColor == .black)
        #expect(style.backgroundOpacity == 0)
        #expect(style.strokeWidth == 3)
        #expect(style.backgroundAlpha == 0)
        #expect(style.uiFont(pointSize: 20).fontName == UIFont.systemFont(ofSize: 20, weight: .bold).fontName)
    }

    @Test func savedJSONUsesTheNewKeysOnly() {
        let json = SubtitleStyle.default.json
        #expect(json.contains(#""weight":"bold""#))
        #expect(json.contains(#""outlineWidth":3"#))
        #expect(json.contains(#""outlineColor":"black""#))
        #expect(json.contains(#""backgroundOpacity":0"#))
        #expect(!json.contains(#""bold":"#))
    }

    @Test func everyNewFieldSurvivesARoundTrip() {
        let style = SubtitleStyle(weight: .medium, outlineWidth: 6, outlineColor: .navy, backgroundOpacity: 40)
        #expect(SubtitleStyle.decoded(from: style.json) == style)
    }

    // MARK: Decode and migration

    @Test func theOldBoldKeyIsRead() {
        #expect(SubtitleStyle.decoded(from: #"{"bold":false}"#).weight == .regular)
        #expect(SubtitleStyle.decoded(from: #"{"bold":true}"#).weight == .bold)
    }

    @Test func theNewWeightKeyWinsOverTheOldBold() {
        #expect(SubtitleStyle.decoded(from: #"{"weight":"heavy","bold":false}"#).weight == .heavy)
        #expect(SubtitleStyle.decoded(from: #"{"weight":"regular","bold":true}"#).weight == .regular)
    }

    @Test func anInvalidWeightFallsBackToTheOldBoldThenTheDefault() {
        #expect(SubtitleStyle.decoded(from: #"{"weight":"ultra","bold":false}"#).weight == .regular)
        #expect(SubtitleStyle.decoded(from: #"{"weight":"ultra"}"#).weight == .bold)
        #expect(SubtitleStyle.decoded(from: #"{"weight":3}"#).weight == .bold)
        #expect(SubtitleStyle.decoded(from: #"{"weight":"heavy","bold":"yes"}"#).weight == .heavy)
    }

    @Test func outlineAndPanelAreRead() {
        let style = SubtitleStyle.decoded(from: #"{"outlineWidth":6,"outlineColor":"wine","backgroundOpacity":40}"#)
        #expect(style.outlineWidth == 6)
        #expect(style.outlineColor == .wine)
        #expect(style.backgroundOpacity == 40)
        #expect(style.backgroundAlpha == 0.4)
    }

    @Test func outOfRangeOutlineAndPanelAreClamped() {
        let high = SubtitleStyle.decoded(from: #"{"outlineWidth":99,"backgroundOpacity":250}"#)
        #expect(high.outlineWidth == 8)
        #expect(high.backgroundOpacity == 100)
        let low = SubtitleStyle.decoded(from: #"{"outlineWidth":-4,"backgroundOpacity":-5}"#)
        #expect(low.outlineWidth == 0)
        #expect(low.backgroundOpacity == 0)
    }

    @Test func wrongTypesFallBackPerField() {
        let style = SubtitleStyle.decoded(
            from: #"{"outlineWidth":"thick","outlineColor":"pink","backgroundOpacity":4.5,"sizeStep":2}"#)
        #expect(style.outlineWidth == 3)
        #expect(style.outlineColor == .black)
        #expect(style.backgroundOpacity == 0)
        #expect(style.sizeStep == 2)
    }

    @Test func clampedFixesNewValuesSetDirectly() {
        var style = SubtitleStyle.default
        style.outlineWidth = Int.max
        style.backgroundOpacity = Int.min
        let fixed = style.clamped()
        #expect(fixed.outlineWidth == 8)
        #expect(fixed.backgroundOpacity == 0)
        #expect(style.strokeWidth == 8)
        #expect(style.backgroundAlpha == 0)
    }

    // MARK: Steps

    @Test func weightStepsRunFromRegularToHeavy() {
        var style = SubtitleStyle(weight: .regular)
        #expect(!style.canWeightDown)
        let below = style.stepWeight(-1)
        #expect(below == false)
        #expect(style.weight == .regular)
        let seen = (0..<4).map { _ -> SubtitleWeight in
            style.stepWeight(1)
            return style.weight
        }
        #expect(seen == [.medium, .semibold, .bold, .heavy])
        #expect(!style.canWeightUp)
        let past = style.stepWeight(1)
        #expect(past == false)
        #expect(style.weight == .heavy)
        let huge = style.stepWeight(Int.min)
        #expect(huge == false)
        #expect(style.weight == .regular)
    }

    @Test func outlineStepsStopAtBothEnds() {
        var style = SubtitleStyle.default
        let thicker = style.stepOutline(1)
        #expect(thicker)
        #expect(style.outlineWidth == 4)
        let top = style.stepOutline(Int.max)
        #expect(top == false)
        #expect(style.outlineWidth == 8)
        let bottom = style.stepOutline(-20)
        #expect(bottom == false)
        #expect(style.outlineWidth == 0)
        #expect(!style.canOutlineDown)
    }

    @Test func backgroundStepsByTenPercent() {
        var style = SubtitleStyle.default
        let first = style.stepBackground(1)
        #expect(first)
        #expect(style.backgroundOpacity == 10)
        let top = style.stepBackground(Int.max)
        #expect(top == false)
        #expect(style.backgroundOpacity == 100)
        let down = style.stepBackground(-1)
        #expect(down)
        #expect(style.backgroundOpacity == 90)
        let bottom = style.stepBackground(Int.min)
        #expect(bottom == false)
        #expect(style.backgroundOpacity == 0)
    }

    // MARK: Bold as a shortcut over the weight

    @Test func semiboldAndHeavierCountAsBold() {
        #expect(!SubtitleWeight.regular.isBold)
        #expect(!SubtitleWeight.medium.isBold)
        #expect(SubtitleWeight.semibold.isBold)
        #expect(SubtitleWeight.bold.isBold)
        #expect(SubtitleWeight.heavy.isBold)
    }

    @Test func togglingBoldPicksBoldOrRegular() {
        var style = SubtitleStyle(weight: .heavy)
        style.bold.toggle()
        #expect(style.weight == .regular)
        style.weight = .medium
        style.bold.toggle()
        #expect(style.weight == .bold)
    }

    @Test func aPresetDrawsEveryWeight() {
        func weight(of font: UIFont) -> CGFloat {
            let traits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
            return (traits?[.weight] as? CGFloat) ?? 0
        }
        let weights = SubtitleWeight.allCases.map { weight(of: SubtitleStyle(weight: $0).uiFont(pointSize: 20)) }
        #expect(weights == weights.sorted())
        #expect(weights.first! < weights.last!)
    }

    // MARK: Resets and texts

    @Test func resetFontRestoresOutlineAndPanelAndKeepsThePlace() {
        var style = SubtitleStyle(
            up: 0.3, right: -0.1, weight: .heavy, outlineWidth: 7, outlineColor: .grey, backgroundOpacity: 60)
        #expect(!style.isFontDefault)
        style.resetFont()
        #expect(style.isFontDefault)
        #expect(style.weight == .bold && style.outlineWidth == 3 && style.outlineColor == .black)
        #expect(style.backgroundOpacity == 0)
        #expect(style.up == 0.3 && style.right == -0.1)
    }

    @Test func eachNewFieldAloneLeavesTheFontGroupChanged() {
        #expect(!SubtitleStyle(weight: .medium).isFontDefault)
        #expect(!SubtitleStyle(outlineWidth: 0).isFontDefault)
        #expect(!SubtitleStyle(outlineColor: .navy).isFontDefault)
        #expect(!SubtitleStyle(backgroundOpacity: 10).isFontDefault)
    }

    @Test func valueTexts() {
        #expect(SubtitleStyle.default.outlineText == "3")
        #expect(SubtitleStyle.default.outlineSpoken == "3 of 8")
        #expect(SubtitleStyle(outlineWidth: 0).outlineText == "Off")
        #expect(SubtitleStyle(outlineWidth: 0).outlineSpoken == "Off")
        #expect(SubtitleStyle.default.backgroundText == "Off")
        #expect(SubtitleStyle(backgroundOpacity: 40).backgroundText == "40%")
        #expect(SubtitleStyle(backgroundOpacity: 40).backgroundSpoken == "40 percent")
        #expect(SubtitleStyle.default.previewSpoken == "Bold, outline 3 of 8 black, background Off")
        #expect(SubtitleStyle(weight: .semibold).weight.title == "Semibold")
    }

    @Test func editedClampsTheSavedText() {
        let next = SubtitleStyle.edited("") { $0.outlineWidth = 40 }
        #expect(SubtitleStyle.decoded(from: next).outlineWidth == 8)
    }
}

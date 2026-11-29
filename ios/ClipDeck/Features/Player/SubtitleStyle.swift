import Foundation
import UIKit

/// The font families the style can choose from. Japanese text always falls back to a fixed Hiragino face.
nonisolated enum SubtitleFont: String, Codable, CaseIterable, Sendable {
    case sans, rounded, serif

    /// Name shown in the style menu.
    var title: String {
        switch self {
        case .sans: return "Sans"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        }
    }
}

/// The line's font weight, lightest first. Semibold and heavier count as bold.
nonisolated enum SubtitleWeight: String, Codable, CaseIterable, Sendable {
    case regular, medium, semibold, bold, heavy

    var title: String { rawValue.capitalized }
    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    var isBold: Bool { index >= SubtitleWeight.semibold.index }

    var uiWeight: UIFont.Weight {
        switch self {
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        }
    }
}

/// The outline colours, all dark so the white text keeps its contrast. Picked in oklch (L C h noted per case).
nonisolated enum SubtitleOutlineColor: String, Codable, CaseIterable, Sendable {
    case black, grey, navy, wine

    var title: String { rawValue.capitalized }

    var uiColor: UIColor {
        switch self {
        case .black: return .black
        case .grey: return UIColor(red: 0.334, green: 0.334, blue: 0.334, alpha: 1) // oklch(0.45 0 0)
        case .navy: return UIColor(red: 0.064, green: 0.182, blue: 0.415, alpha: 1) // oklch(0.32 0.11 262)
        case .wine: return UIColor(red: 0.370, green: 0.062, blue: 0.126, alpha: 1) // oklch(0.32 0.11 15)
        }
    }
}

/// How the line on the video is drawn: font, weight, size and place. One global value, saved as JSON under
/// `player.subtitleStyle`. The size is an Int step. The position is a continuous fraction of the video region (`up`,
/// `right`), rounded to 4 decimals on every write so repeated taps never drift. The default is today's look.
///
/// Decoding is tolerant: every field falls back to its default when missing or invalid, unknown fields are
/// ignored (a later build may add some), and every field is clamped to its range. The position reads `up`/`right`,
/// or else the old `upSteps`/`rightSteps` x 0.05; it is always written under the new keys only. The weight reads `weight`,
/// or else the old `bold` (true is Bold, false Regular). A picked font that is no longer
/// installed is dropped on read and the style uses Sans.
/// Not `RawRepresentable` on purpose: a type that is both that and `Codable` recurses forever.
nonisolated struct SubtitleStyle: Codable, Equatable, Sendable {
    /// Size steps: scale = 1 + 0.1 x step, so 60% to 200%.
    static let sizeRange = -4...10
    /// How far up, as a fraction of the region height. 0 is the default bottom place; nothing goes lower.
    static let upRange: ClosedRange<Double> = 0...0.90
    /// How far sideways, as a fraction of the region width. Negative is left.
    static let rightRange: ClosedRange<Double> = -0.40...0.40
    /// One arrow tap moves the line by this fraction.
    static let positionStep = 0.05
    /// The `UserDefaults.standard` key holding the JSON.
    static let storageKey = "player.subtitleStyle"
    /// The line is never smaller than this many points, however small the video area is.
    static let minimumPointSize: CGFloat = 12
    /// Outline width in percent of the point size (the attributed string's stroke width). 0 is no outline.
    static let outlineRange = 0...8
    static let defaultOutlineWidth = 3
    /// Background panel opacity in percent, moved in steps of `backgroundStep`. 0 is no panel.
    static let backgroundRange = 0...100
    static let backgroundStep = 10
    static let `default` = SubtitleStyle()

    var font: SubtitleFont
    var weight: SubtitleWeight
    var sizeStep: Int
    var up: Double
    var right: Double
    /// PostScript name of a font picked in the system font picker. When set it takes the place of `font`; picking a
    /// preset clears it. Not checked here (tests build styles with synthetic names); decoding and drawing check it.
    var pickedFontName: String?
    var outlineWidth: Int
    var outlineColor: SubtitleOutlineColor
    var backgroundOpacity: Int

    /// Semibold or heavier. Setting it picks Bold or Regular, so the Bold control is a shortcut over the weight.
    var bold: Bool {
        get { weight.isBold }
        set { weight = newValue ? .bold : .regular }
    }

    /// `weight` wins over `bold` when both are given.
    init(
        font: SubtitleFont = .sans, bold: Bool = true, sizeStep: Int = 0, up: Double = 0, right: Double = 0,
        pickedFontName: String? = nil, weight: SubtitleWeight? = nil,
        outlineWidth: Int = SubtitleStyle.defaultOutlineWidth,
        outlineColor: SubtitleOutlineColor = .black, backgroundOpacity: Int = 0
    ) {
        self.pickedFontName = pickedFontName
        self.font = font
        self.weight = weight ?? (bold ? .bold : .regular)
        self.sizeStep = Self.clamp(sizeStep, to: Self.sizeRange)
        self.up = Self.clampPosition(up, to: Self.upRange)
        self.right = Self.clampPosition(right, to: Self.rightRange)
        self.outlineWidth = Self.clamp(outlineWidth, to: Self.outlineRange)
        self.outlineColor = outlineColor
        self.backgroundOpacity = Self.clamp(backgroundOpacity, to: Self.backgroundRange)
    }

    private enum CodingKeys: String, CodingKey {
        case font, weight, sizeStep, up, right, pickedFontName, outlineWidth, outlineColor, backgroundOpacity
    }

    /// Keys of older builds (read only, never written): the position in steps, and the weight as a Bool.
    private enum LegacyKeys: String, CodingKey {
        case upSteps, rightSteps, bold
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = SubtitleStyle.default
        let savedName: String? = try? container.decodeIfPresent(String.self, forKey: .pickedFontName)
        // A picked font that is gone (for example a downloaded font that was deleted) is dropped and Sans is used.
        let installedName: String? = savedName.flatMap { Self.isInstalled($0) ? $0 : nil }
        let dropped = savedName != nil && installedName == nil
        let savedFont: SubtitleFont = (try? container.decodeIfPresent(SubtitleFont.self, forKey: .font)) ?? fallback.font
        let legacy = try? decoder.container(keyedBy: LegacyKeys.self)
        let upFraction: Double? = try? container.decodeIfPresent(Double.self, forKey: .up)
        let rightFraction: Double? = try? container.decodeIfPresent(Double.self, forKey: .right)
        let upOld: Int? = try? legacy?.decodeIfPresent(Int.self, forKey: .upSteps)
        let rightOld: Int? = try? legacy?.decodeIfPresent(Int.self, forKey: .rightSteps)
        let savedWeight: SubtitleWeight? = try? container.decodeIfPresent(SubtitleWeight.self, forKey: .weight)
        let boldOld: Bool? = try? legacy?.decodeIfPresent(Bool.self, forKey: .bold)
        self.init(
            font: dropped ? .sans : savedFont,
            sizeStep: (try? container.decodeIfPresent(Int.self, forKey: .sizeStep)) ?? fallback.sizeStep,
            up: upFraction ?? upOld.map { Double($0) * Self.positionStep } ?? fallback.up,
            right: rightFraction ?? rightOld.map { Double($0) * Self.positionStep } ?? fallback.right,
            pickedFontName: installedName,
            weight: savedWeight ?? boldOld.map { $0 ? SubtitleWeight.bold : .regular } ?? fallback.weight,
            outlineWidth: (try? container.decodeIfPresent(Int.self, forKey: .outlineWidth)) ?? fallback.outlineWidth,
            outlineColor: (try? container.decodeIfPresent(SubtitleOutlineColor.self, forKey: .outlineColor))
                ?? fallback.outlineColor,
            backgroundOpacity: (try? container.decodeIfPresent(Int.self, forKey: .backgroundOpacity))
                ?? fallback.backgroundOpacity
        )
    }

    /// Whether a font with this PostScript name can be built right now.
    static func isInstalled(_ postScriptName: String) -> Bool {
        !postScriptName.isEmpty && UIFont(name: postScriptName, size: 12) != nil
    }

    static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    /// A position value inside its range and rounded to 4 decimals (NaN gives 0). Every write goes through this, so
    /// 18 taps of 0.05 land on exactly 0.90.
    static func clampPosition(_ value: Double, to range: ClosedRange<Double>) -> Double {
        guard !value.isNaN else { return 0 }
        let inside = min(max(value, range.lowerBound), range.upperBound)
        return (inside * 10_000).rounded() / 10_000
    }

    /// The same style with every field inside its range (for a value built by setting the properties directly).
    func clamped() -> SubtitleStyle {
        SubtitleStyle(
            font: font, sizeStep: sizeStep, up: up, right: right, pickedFontName: pickedFontName, weight: weight,
            outlineWidth: outlineWidth, outlineColor: outlineColor, backgroundOpacity: backgroundOpacity
        )
    }

    /// The default style has no picked font. Both groups are at their defaults.
    var isDefault: Bool { clamped() == SubtitleStyle.default }

    /// Everything but the position (font, picked font, weight, size, outline and panel) is at its default.
    var isFontDefault: Bool {
        var now = clamped()
        now.resetPosition()
        return now == SubtitleStyle.default
    }

    /// Up and right are both at their defaults.
    var isPositionDefault: Bool {
        let now = clamped()
        return now.up == SubtitleStyle.default.up && now.right == SubtitleStyle.default.right
    }

    /// Restores everything but the position: font, picked font, weight, size, outline and panel.
    mutating func resetFont() {
        let (up, right) = (self.up, self.right)
        self = SubtitleStyle(up: up, right: right)
    }

    /// Restores up and right. The font group stays.
    mutating func resetPosition() {
        up = SubtitleStyle.default.up
        right = SubtitleStyle.default.right
    }

    /// 0.6 ... 2.0.
    var scale: Double { Double(10 + Self.clamp(sizeStep, to: Self.sizeRange)) / 10 }

    // MARK: Steps

    /// Each mutator clamps and returns whether another step in the same direction is still possible
    /// (false at the limit, and for a delta of 0), so a menu can disable its button.
    @discardableResult
    mutating func stepSize(_ delta: Int) -> Bool {
        sizeStep = Self.clampedSum(sizeStep, delta, to: Self.sizeRange)
        return delta > 0 ? canSizeUp : (delta < 0 ? canSizeDown : false)
    }

    /// A positive delta moves the line up by 0.05 each, from wherever it is now (not onto a grid).
    @discardableResult
    mutating func stepUp(_ delta: Int) -> Bool {
        up = Self.positionSum(up, delta, to: Self.upRange)
        return delta > 0 ? canMoveUp : (delta < 0 ? canMoveDown : false)
    }

    /// A positive delta moves the line right, a negative one left.
    @discardableResult
    mutating func stepRight(_ delta: Int) -> Bool {
        right = Self.positionSum(right, delta, to: Self.rightRange)
        return delta > 0 ? canMoveRight : (delta < 0 ? canMoveLeft : false)
    }

    /// A positive delta is heavier, from Regular up to Heavy.
    @discardableResult
    mutating func stepWeight(_ delta: Int) -> Bool {
        let all = SubtitleWeight.allCases
        weight = all[Self.clampedSum(weight.index, delta, to: 0...(all.count - 1))]
        return delta > 0 ? canWeightUp : (delta < 0 ? canWeightDown : false)
    }

    /// A positive delta is a thicker outline, by one percent of the point size each.
    @discardableResult
    mutating func stepOutline(_ delta: Int) -> Bool {
        outlineWidth = Self.clampedSum(outlineWidth, delta, to: Self.outlineRange)
        return delta > 0 ? canOutlineUp : (delta < 0 ? canOutlineDown : false)
    }

    /// A positive delta makes the panel more opaque, by `backgroundStep` percent each.
    @discardableResult
    mutating func stepBackground(_ delta: Int) -> Bool {
        let steps = Self.backgroundRange.upperBound / Self.backgroundStep
        backgroundOpacity = Self.clampedSum(
            backgroundOpacity, Self.clamp(delta, to: -steps...steps) * Self.backgroundStep, to: Self.backgroundRange)
        return delta > 0 ? canBackgroundUp : (delta < 0 ? canBackgroundDown : false)
    }

    /// The value clamped first, then the delta added and clamped again, so a field set to Int.max or Int.min in
    /// code (or a huge delta) can't overflow and trap.
    static func clampedSum(_ value: Int, _ delta: Int, to range: ClosedRange<Int>) -> Int {
        let base = clamp(value, to: range)
        let (sum, overflow) = base.addingReportingOverflow(delta)
        if overflow { return delta > 0 ? range.upperBound : range.lowerBound }
        return clamp(sum, to: range)
    }

    /// The value clamped first, then `delta` x 0.05 added and clamped and rounded again (a huge delta can't trap).
    static func positionSum(_ value: Double, _ delta: Int, to range: ClosedRange<Double>) -> Double {
        clampPosition(clampPosition(value, to: range) + Double(delta) * positionStep, to: range)
    }

    var canSizeUp: Bool { sizeStep < Self.sizeRange.upperBound }
    var canSizeDown: Bool { sizeStep > Self.sizeRange.lowerBound }
    var canMoveUp: Bool { Self.clampPosition(up, to: Self.upRange) < Self.upRange.upperBound }
    var canMoveDown: Bool { Self.clampPosition(up, to: Self.upRange) > Self.upRange.lowerBound }
    var canMoveRight: Bool { Self.clampPosition(right, to: Self.rightRange) < Self.rightRange.upperBound }
    var canMoveLeft: Bool { Self.clampPosition(right, to: Self.rightRange) > Self.rightRange.lowerBound }
    var canWeightUp: Bool { weight != SubtitleWeight.allCases.last }
    var canWeightDown: Bool { weight != SubtitleWeight.allCases.first }
    var canOutlineUp: Bool { Self.clamp(outlineWidth, to: Self.outlineRange) < Self.outlineRange.upperBound }
    var canOutlineDown: Bool { Self.clamp(outlineWidth, to: Self.outlineRange) > Self.outlineRange.lowerBound }
    var canBackgroundUp: Bool { Self.clamp(backgroundOpacity, to: Self.backgroundRange) < Self.backgroundRange.upperBound }
    var canBackgroundDown: Bool {
        Self.clamp(backgroundOpacity, to: Self.backgroundRange) > Self.backgroundRange.lowerBound
    }

    // MARK: Drawing

    /// The stroke width for the attributed string, in percent of the point size (drawn negative: fill and stroke).
    var strokeWidth: CGFloat { CGFloat(Self.clamp(outlineWidth, to: Self.outlineRange)) }
    /// 0 ... 1; 0 draws no panel.
    var backgroundAlpha: Double { Double(Self.clamp(backgroundOpacity, to: Self.backgroundRange)) / 100 }

    // MARK: Saved form

    /// The JSON to save. Keys are sorted so the same style always gives the same text.
    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(clamped()) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// Reads a saved value. Nothing, garbage or a non-object gives the default; a partial or out-of-range
    /// object keeps what is valid and clamps the rest.
    static func decoded(from json: String?) -> SubtitleStyle {
        guard let json, let data = json.data(using: .utf8),
              let style = try? JSONDecoder().decode(SubtitleStyle.self, from: data)
        else { return .default }
        return style
    }

    static func edited(_ stored: String, _ change: (inout SubtitleStyle) -> Void) -> String {
        var next = decoded(from: stored)
        change(&next)
        return next.clamped().json
    }

    /// A style for a UI-test seed. Like `decoded(from:)`, but a picked font name that isn't installed is kept in the
    /// saved text, so a test can prove the read drops it later.
    static func seeded(from json: String?) -> SubtitleStyle {
        var style = decoded(from: json)
        if style.pickedFontName == nil, let data = json?.data(using: .utf8),
           let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let name = object["pickedFontName"] as? String, !name.isEmpty {
            style.pickedFontName = name
        }
        return style
    }

    /// The value after `-uiTestingSubtitleStyle` in a launch argument list, or nil.
    static func seedJSON(in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: "-uiTestingSubtitleStyle"), index + 1 < arguments.count else {
            return nil
        }
        return arguments[index + 1]
    }

    // MARK: Font

    /// The Japanese fallback face for the font and weight, or nil when the system cascade is used (a preset Sans,
    /// which falls back to Hiragino Sans by itself). Hiragino Maru Gothic has one weight, so Rounded ignores Bold
    /// here. A picked font always gets an explicit face: its closest preset's Hiragino face.
    var japaneseFallbackName: String? {
        if let base = pickedBaseFont(size: Self.minimumPointSize) {
            return Self.hiraginoFace(for: Self.closestPreset(of: base), bold: bold)
        }
        let preset: SubtitleFont = pickedFontName == nil ? font : .sans
        switch preset {
        case .sans: return nil
        case .rounded: return Self.hiraginoFace(for: .rounded, bold: bold)
        case .serif: return Self.hiraginoFace(for: .serif, bold: bold)
        }
    }

    /// The fixed Hiragino face Japanese falls back to for a preset: W3, or W6 with Bold; Maru Gothic has only W4.
    static func hiraginoFace(for preset: SubtitleFont, bold: Bool) -> String {
        switch preset {
        case .sans: return bold ? "HiraginoSans-W6" : "HiraginoSans-W3"
        case .rounded: return "HiraMaruProN-W4"
        case .serif: return bold ? "HiraMinProN-W6" : "HiraMinProN-W3"
        }
    }

    /// The preset a picked font is closest to, from its names and symbolic traits. Pure, and the first match wins:
    /// "Mincho" or "Serif" in a name (and no "Sans") is Serif; "Rounded" or "Maru" is Rounded; a serif family class
    /// is Serif; anything else is Sans.
    static func closestPreset(
        familyName: String, fontName: String, traits: UIFontDescriptor.SymbolicTraits
    ) -> SubtitleFont {
        let names = [familyName, fontName].map { $0.lowercased() }
        func anyName(containing word: String) -> Bool { names.contains { $0.contains(word) } }
        if (anyName(containing: "mincho") || anyName(containing: "serif")) && !anyName(containing: "sans") {
            return .serif
        }
        if anyName(containing: "rounded") || anyName(containing: "maru") { return .rounded }
        let serifClasses: [UIFontDescriptor.SymbolicTraits] = [
            .classOldStyleSerifs, .classTransitionalSerifs, .classModernSerifs,
            .classClarendonSerifs, .classSlabSerifs, .classFreeformSerifs,
        ]
        if serifClasses.contains(traits.intersection(.classMask)) { return .serif }
        return .sans
    }

    static func closestPreset(of font: UIFont) -> SubtitleFont {
        closestPreset(familyName: font.familyName, fontName: font.fontName, traits: font.fontDescriptor.symbolicTraits)
    }

    /// The picked font at a size, or nil when none is picked or it is no longer installed.
    private func pickedBaseFont(size: CGFloat) -> UIFont? {
        guard let name = pickedFontName, !name.isEmpty else { return nil }
        return UIFont(name: name, size: size)
    }

    /// The picked font's family name for display, or nil when none is picked or it is gone.
    var pickedFamilyName: String? { pickedBaseFont(size: Self.minimumPointSize)?.familyName }

    /// The one rule for "this face is bold". A font that reports a non-zero weight trait is judged by it: a weight
    /// of semibold or heavier (0.3), or the bold symbolic trait. A missing or exactly 0.0 weight says nothing (iOS
    /// reports 0.0 for Arial Rounded MT Bold, which is bold-only), so then the bold symbolic trait or the name
    /// ("bold", "heavy", "black") decides. A light face (negative weight) named "...Black" is therefore not bold.
    static func isBoldFace(_ font: UIFont) -> Bool {
        let traits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        return isBoldFace(
            weight: (traits?[.weight] as? NSNumber)?.doubleValue,
            hasBoldTrait: font.fontDescriptor.symbolicTraits.contains(.traitBold),
            name: font.fontName)
    }

    /// The rule itself, on plain values so it can be tested without an installed font.
    static func isBoldFace(weight: Double?, hasBoldTrait: Bool, name: String) -> Bool {
        if let weight, weight != 0 { return weight >= 0.3 || hasBoldTrait }
        if hasBoldTrait { return true }
        let lowered = name.lowercased()
        return lowered.contains("bold") || lowered.contains("heavy") || lowered.contains("black")
    }

    /// The family's bold face, or nil when it has none. A font that is already bold is its own bold face. There is
    /// no faux bold: without a real bold face the regular one is drawn unchanged.
    private static func boldFace(of base: UIFont, size: CGFloat) -> UIFont? {
        if isBoldFace(base) { return base }
        guard let descriptor = base.fontDescriptor.withSymbolicTraits(.traitBold) else { return nil }
        let face = UIFont(descriptor: descriptor, size: size)
        guard isBoldFace(face), face.familyName == base.familyName else {
            return nil
        }
        return face
    }

    /// True when a picked font has a real bold face. False when none is picked or the font has no bold weight.
    var pickedFontHasBold: Bool {
        guard let base = pickedBaseFont(size: Self.minimumPointSize) else { return false }
        return Self.boldFace(of: base, size: Self.minimumPointSize) != nil
    }

    /// True when a picked font's family has only bold faces (for example Arial Rounded MT Bold), so it is drawn bold
    /// even with Bold off. False when none is picked or the family also has a face that is not bold.
    var pickedFontIsAlwaysBold: Bool {
        guard let base = pickedBaseFont(size: Self.minimumPointSize), Self.isBoldFace(base) else { return false }
        let faceNames = UIFont.fontNames(forFamilyName: base.familyName)
        let hasLighterFace = faceNames.contains { name in
            guard let face = UIFont(name: name, size: Self.minimumPointSize) else { return false }
            return !Self.isBoldFace(face)
        }
        return !hasLighterFace
    }

    /// Point size for a text style: today's Dynamic Type size x the size scale, never more than a quarter of the
    /// region height (and never below `minimumPointSize`).
    func pointSize(textStyle: UIFont.TextStyle = .title3, regionHeight: CGFloat) -> CGFloat {
        let preferred = UIFont.preferredFont(forTextStyle: textStyle).pointSize
        let scaled = UIFontMetrics(forTextStyle: textStyle).scaledValue(for: preferred)
        return Self.cappedPointSize(scaled * CGFloat(scale), regionHeight: regionHeight)
    }

    static func cappedPointSize(_ size: CGFloat, regionHeight: CGFloat) -> CGFloat {
        min(size, max(minimumPointSize, regionHeight / 4))
    }

    /// The one place a style becomes a font. A preset uses the weight itself; a picked font only has its regular and
    /// bold faces, so Semibold and heavier draw its bold face. The default style gives the system bold font, as the
    /// line used before styles existed.
    func uiFont(pointSize: CGFloat) -> UIFont {
        if let base = pickedBaseFont(size: pointSize) {
            return pickedUIFont(base: base, pointSize: pointSize)
        }
        // A picked font that is gone leaves Sans.
        let preset: SubtitleFont = pickedFontName == nil ? font : .sans
        let system = UIFont.systemFont(ofSize: pointSize, weight: weight.uiWeight)
        let design: UIFontDescriptor.SystemDesign
        switch preset {
        case .sans: return system
        case .rounded: design = .rounded
        case .serif: design = .serif
        }
        var descriptor = system.fontDescriptor.withDesign(design) ?? system.fontDescriptor
        if let fallbackName = japaneseFallbackName {
            let fallback = UIFontDescriptor(fontAttributes: [.name: fallbackName])
            descriptor = descriptor.addingAttributes([.cascadeList: [fallback]])
        }
        return UIFont(descriptor: descriptor, size: pointSize)
    }

    /// A picked font: its bold face when Bold is on and it has one (otherwise the regular face, unchanged), with a
    /// cascade to the closest preset's Hiragino face for the Japanese glyphs it lacks.
    private func pickedUIFont(base: UIFont, pointSize: CGFloat) -> UIFont {
        let face = bold ? (Self.boldFace(of: base, size: pointSize) ?? base) : base
        let fallback = UIFontDescriptor(fontAttributes: [
            .name: Self.hiraginoFace(for: Self.closestPreset(of: base), bold: bold),
        ])
        let descriptor = face.fontDescriptor.addingAttributes([.cascadeList: [fallback]])
        return UIFont(descriptor: descriptor, size: pointSize)
    }

    func uiFont(textStyle: UIFont.TextStyle = .title3, regionHeight: CGFloat) -> UIFont {
        uiFont(pointSize: pointSize(textStyle: textStyle, regionHeight: regionHeight))
    }
}

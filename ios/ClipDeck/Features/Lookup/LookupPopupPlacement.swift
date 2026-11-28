import Foundation

/// Where the dictionary popup sits until the user moves it (T-029b): the one place its reset (↺📄) goes back to.
nonisolated enum LookupPopupPlacement {
    static let margin: CGFloat = 16
    static let landscapeSize = CGSize(width: 300, height: 200)
    static let portraitHeight: CGFloat = 260

    /// `area` is where the popup may be: the video column inside the safe area (landscape) or the safe area (portrait).
    /// Landscape: the top-trailing corner, 16 pt in. Portrait: full width less 16 pt each side, just above the bottom.
    static func defaultFrame(in area: CGRect, isLandscape: Bool) -> CGRect {
        let room = CGSize(width: max(0, area.width - 2 * margin), height: max(0, area.height - 2 * margin))
        let width = isLandscape ? min(landscapeSize.width, room.width) : room.width
        let height = min(isLandscape ? landscapeSize.height : portraitHeight, room.height)
        let x = isLandscape ? area.maxX - margin - width : area.minX + margin
        let y = isLandscape ? area.minY + margin : area.maxY - margin - height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// UserDefaults keys of the remembered frame, one per orientation (JSON, see `json(for:)`).
    static let portraitKey = "lookup.popupFrame.portrait"
    static let landscapeKey = "lookup.popupFrame.landscape"
    /// The same for the popup in Make a Card, which remembers its own place.
    static let editorPortraitKey = "cardEditor.popupFrame.portrait"
    static let editorLandscapeKey = "cardEditor.popupFrame.landscape"

    static func json(for frame: CGRect) -> String {
        (try? JSONEncoder().encode(frame)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    /// The remembered frame, or nil when there is none or it isn't a usable rectangle. The host clamps it to the current area.
    static func frame(fromJSON json: String) -> CGRect? {
        guard let frame = try? JSONDecoder().decode(CGRect.self, from: Data(json.utf8)),
              [frame.origin.x, frame.origin.y, frame.size.width, frame.size.height].allSatisfy(\.isFinite),
              frame.size.width > 0, frame.size.height > 0
        else { return nil }
        return frame
    }
}

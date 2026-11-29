import SwiftUI
import Testing
@testable import ClipDeck

/// T-044: the oklch helper behind `Color(oklch:)`, checked against known sRGB points.
struct OKLCHColorTests {
    private func expectClose(_ actual: [Double], _ expected: [Double], tolerance: Double = 0.001) {
        for (a, e) in zip(actual, expected) {
            #expect(abs(a - e) < tolerance, "\(actual) is not \(expected)")
        }
    }

    @Test func whiteAndBlack() {
        expectClose(Color.linearSRGB(oklch: 1, 0, 0), [1, 1, 1])
        expectClose(Color.linearSRGB(oklch: 0, 0, 0), [0, 0, 0])
    }

    @Test func pureRed() {
        expectClose(Color.linearSRGB(oklch: 0.627955, 0.257683, 29.2339), [1, 0, 0])
    }

    @Test func tileHuesStayInsideSRGB() {
        let hues: [(Double, Double, Double)] = [
            (0.68, 0.16, 25), (0.72, 0.15, 58), (0.68, 0.15, 145), (0.68, 0.12, 232), (0.64, 0.15, 295), (0.66, 0.17, 355),
        ]
        for (l, c, h) in hues {
            #expect(Color.linearSRGB(oklch: l, c, h).allSatisfy { (0...1).contains($0) })
        }
    }
}

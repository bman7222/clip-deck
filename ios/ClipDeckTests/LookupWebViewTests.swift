import SwiftUI
import Testing
import UIKit
import WebKit
@testable import ClipDeck

/// T-029a AC-3: the popup's web view runs no script, keeps no data and leaves the inline page for nothing.
@MainActor
struct LookupWebViewTests {
    final class FakeAction: WKNavigationAction {
        private let fake: URLRequest
        init(_ url: String) {
            fake = URLRequest(url: URL(string: url)!)
            super.init()
        }
        override var request: URLRequest { fake }
    }

    private func find(in view: UIView) -> WKWebView? {
        if let web = view as? WKWebView { return web }
        for sub in view.subviews { if let web = find(in: sub) { return web } }
        return nil
    }

    /// Hosts `LookupWebView` in a window and returns the web view it made (and the window, which must stay alive).
    private func hosted(_ html: String, probe: LookupTextProbe? = nil) async throws -> (WKWebView, UIWindow) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
        window.frame = CGRect(x: 0, y: 0, width: 320, height: 240)
        let host = UIHostingController(rootView: LookupWebView(html: html, probe: probe).frame(width: 320, height: 240))
        window.rootViewController = host
        window.isHidden = false
        for _ in 0..<100 where find(in: host.view) == nil {
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        return (try #require(find(in: host.view), "LookupWebView made a WKWebView"), window)
    }

    @Test func javaScriptIsOffAndTheStoreKeepsNothing() async throws {
        let (web, window) = try await hosted("<html><head><title>static</title></head><body>x</body></html>")
        defer { window.isHidden = true }
        #expect(web.configuration.defaultWebpagePreferences.allowsContentJavaScript == false)
        #expect(web.configuration.websiteDataStore.isPersistent == false)
        #expect(web.navigationDelegate is LookupWebView.Coordinator)
    }

    @Test func aScriptInThePageNeverRuns() async throws {
        let (web, window) = try await hosted(
            "<html><head><title>static</title><script>document.title='ran'</script></head>"
                + "<body onload=\"document.title='onload'\">x</body></html>")
        defer { window.isHidden = true }
        for _ in 0..<250 where web.title != "static" && web.title != "ran" && web.title != "onload" {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(web.title == "static", "The page loaded and no script changed its title: \(String(describing: web.title))")
    }

    @Test func onlyTheInlineLoadIsAllowed() async throws {
        let (web, window) = try await hosted("<p>x</p>")
        defer { window.isHidden = true }
        let coordinator = try #require(web.navigationDelegate as? LookupWebView.Coordinator)
        #expect(await coordinator.webView(web, decidePolicyFor: FakeAction("about:blank")) == .allow)
        for url in ["https://example.com/", "http://127.0.0.1/", "file:///etc/hosts", "data:text/html,x", "about:srcdoc", "clipdeck://x"] {
            #expect(await coordinator.webView(web, decidePolicyFor: FakeAction(url)) == .cancel, "\(url) is cancelled")
        }
    }

    // MARK: T-060 text-hit probe

    private static let textPage =
        "<html><head><title>static</title><script>document.title='ran'</script></head><body style='margin:0'>"
        + "<span id='t' style='font:20px sans-serif'>Hello</span></body></html>"

    private func waitForText(_ probe: LookupTextProbe, at point: CGPoint) async throws -> Bool {
        for _ in 0..<150 {
            if await probe.isText(atWindow: point) { return true }
            try await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @Test func theProbeTellsTextFromBlankAndOutsideWithoutRunningThePage() async throws {
        let probe = LookupTextProbe()
        let (web, window) = try await hosted(Self.textPage, probe: probe)
        defer { window.isHidden = true }
        let origin = web.convert(CGPoint.zero, to: nil)
        #expect(try await waitForText(probe, at: CGPoint(x: origin.x + 10, y: origin.y + 10)), "A point on the word is text")
        #expect(await probe.isText(atWindow: CGPoint(x: origin.x + 280, y: origin.y + 200)) == false, "Blank space is not text")
        #expect(await probe.isText(atWindow: CGPoint(x: origin.x - 5, y: origin.y - 5)) == false, "A point outside the web view is not text")
        #expect(web.title == "static", "The page's own script never ran: \(String(describing: web.title))")
    }

    @Test func theProbeCountsTheEndsOfASelectionAsText() async throws {
        let probe = LookupTextProbe()
        let (web, window) = try await hosted(Self.textPage, probe: probe)
        defer { window.isHidden = true }
        let origin = web.convert(CGPoint.zero, to: nil)
        _ = try await waitForText(probe, at: CGPoint(x: origin.x + 10, y: origin.y + 10))
        let right = try #require(
            try await web.evaluateJavaScript("document.getElementById('t').getBoundingClientRect().right", in: nil, contentWorld: .defaultClient)
                as? Double)
        let beside = CGPoint(x: origin.x + right + 14, y: origin.y + 10)
        #expect(await probe.isText(atWindow: beside) == false, "Beside the word, with no selection, is blank")
        _ = try await web.evaluateJavaScript("getSelection().selectAllChildren(document.body)", in: nil, contentWorld: .defaultClient)
        #expect(await probe.isText(atWindow: beside), "Within 24 pt of the selection's end is a handle")
        probe.clearSelection()
        try await Task.sleep(for: .milliseconds(200))
        #expect(await probe.isText(atWindow: beside) == false, "Clearing the selection ends it")
    }
}

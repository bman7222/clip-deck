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
    private func hosted(_ html: String) async throws -> (WKWebView, UIWindow) {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
        window.frame = CGRect(x: 0, y: 0, width: 320, height: 240)
        let host = UIHostingController(rootView: LookupWebView(html: html).frame(width: 320, height: 240))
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
}

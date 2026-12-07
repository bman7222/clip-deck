import UIKit
import WebKit

/// The app's one script for the popup page. It runs in `.defaultClient`, an isolated content world: it shares the DOM, but
/// the page can't see it and there is no message handler, so nothing can reach back. Only two numbers are put into it.
nonisolated enum LookupTextHit {
    /// True when (x, y) is within 4 pt of selectable text, or within 24 pt of an end of a live selection (its handles).
    static func script(x: Double, y: Double) -> String {
        """
        (function(x,y){
        var s=getSelection();
        if(s.rangeCount&&!s.isCollapsed){
        var q=s.getRangeAt(0).getClientRects();
        if(q.length){
        var a=q[0],b=q[q.length-1];
        if(Math.abs(x-a.left)<=24&&y>=a.top-24&&y<=a.bottom+24)return true;
        if(Math.abs(x-b.right)<=24&&y>=b.top-24&&y<=b.bottom+24)return true;
        }}
        var c=document.caretRangeFromPoint(x,y);
        if(!c)return false;
        var n=c.startContainer;
        if(n.nodeType!==3||!n.nodeValue.trim())return false;
        var e=n.parentElement;
        if(!e||getComputedStyle(e).webkitUserSelect==='none')return false;
        var r=document.createRange();r.selectNodeContents(n);
        var l=r.getClientRects();
        for(var i=0;i<l.length;i++){var k=l[i];
        if(x>=k.left-4&&x<=k.right+4&&y>=k.top-4&&y<=k.bottom+4)return true}
        return false})(\(x),\(y))
        """
    }

    static let clearSelection = "getSelection().removeAllRanges()"
}

/// Asks the popup's web view what is under a touch. Page JavaScript stays off; this runs the fixed script above.
@MainActor
final class LookupTextProbe {
    weak var web: WKWebView?

    /// Whether the window point is on selectable text. A failed call, no web view or a point outside it count as no.
    func isText(atWindow point: CGPoint) async -> Bool {
        guard let web, web.window != nil else { return false }
        let local = web.convert(point, from: nil)
        guard web.bounds.contains(local) else { return false }
        let script = LookupTextHit.script(x: local.x, y: local.y)
        let answer = try? await web.evaluateJavaScript(script, in: nil, contentWorld: .defaultClient)
        return answer as? Bool ?? false
    }

    func clearSelection() {
        guard let web else { return }
        Task { _ = try? await web.evaluateJavaScript(LookupTextHit.clearSelection, in: nil, contentWorld: .defaultClient) }
    }
}

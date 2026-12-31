#if targetEnvironment(simulator)
import SwiftUI

/// Turns the open page for the photographs of the build: "next" scrolls one screen down, "top" goes back up.
/// After each step Walk.txt says whether more of the page is left.
@MainActor enum PreviewWalk {
    private static var ready=false
    static func listen() {
        guard !ready,ProcessInfo.processInfo.environment["PREVIEW_TAB"] != nil else{return}
        ready=true
        let center=CFNotificationCenterGetDarwinNotifyCenter()
        for name in ["vn.viepn.next","vn.viepn.top"] {
            CFNotificationCenterAddObserver(center,nil,{_,_,name,_,_ in
                let top=name.map{$0.rawValue as String}=="vn.viepn.top"
                DispatchQueue.main.async {PreviewWalk.step(top)}
            },name as CFString,nil,.deliverImmediately)
        }
    }
    /// The largest page that scrolls up and down in the front window.
    private static func page()->UIScrollView? {
        guard let window=UIApplication.shared.connectedScenes.compactMap({($0 as? UIWindowScene)?.keyWindow}).first else{return nil}
        var front:UIViewController?=window.rootViewController
        while let next=front?.presentedViewController {front=next}
        var best:UIScrollView?
        func look(_ v:UIView) {
            guard !v.isHidden,v.alpha>0.01 else{return}
            if let s=v as? UIScrollView,s.window != nil,s.convert(s.bounds,to:nil).intersects(window.bounds),s.contentSize.height>s.bounds.height+8,s.contentSize.width<=s.bounds.width+1,
               s.bounds.height>(best?.bounds.height ?? 200) {best=s}
            v.subviews.forEach(look)
        }
        if let view=front?.view {look(view)}
        return best
    }
    static func step(_ top:Bool) {
        let file=URL.documentsDirectory.appendingPathComponent("Walk.txt")
        guard let s=page() else{try? Data("none".utf8).write(to:file);return}
        let inset=s.adjustedContentInset
        let first = -inset.top,last=max(first,s.contentSize.height+inset.bottom-s.bounds.height)
        let sight=s.bounds.height-inset.top-inset.bottom
        let y=top ? first:min(last,s.contentOffset.y+sight*0.86)
        s.setContentOffset(CGPoint(x:s.contentOffset.x,y:y),animated:false)
        try? Data((y<last-4 ? "more":"end").utf8).write(to:file)
    }
}
#endif

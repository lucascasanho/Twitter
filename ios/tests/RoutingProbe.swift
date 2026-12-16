import SwiftUI
import WebKit
import UIKit.UIGestureRecognizerSubclass

// Observe delivery without consuming events or participating in recognition.
@MainActor
private final class TouchTrace: UIGestureRecognizer {
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first {
            let point = touch.location(in: view)
            RoutingProbe.touches += 1
            RoutingProbe.target = "\(Int(point.x)),\(Int(point.y))-\(String(describing: type(of: touch.view ?? UIView())))"
        }
        state = .failed
    }
}

// Compiled only into the disposable simulator app. Never log draft text, URL or account data.
@MainActor
enum RoutingProbe {
    static var testsWebReview: Bool { ProcessInfo.processInfo.arguments.contains("--review-fixture") }
    static var running = false
    static var requests = 0
    static var homeLoaded = false
    static var cancelled = false
    static var touches = 0
    static var target = "none"

    static func loadHome(in view: WKWebView, url: URL) {
        let page = """
        <!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">
        <main><h1>Timeline pronta</h1>
        <button onclick="document.querySelector('[role=dialog]').hidden=false">Novo rascunho web</button>
        <div role="dialog" hidden>
          <textarea aria-label="Rascunho web" rows="4"></textarea>
          <button data-testid="tweetButton" disabled>Tweetar</button>
        </div></main>
        """
        view.loadSimulatedRequest(URLRequest(url: url), responseHTML: page)
    }

    static func start() {
        if running { return }
        running = true
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let file = folder.appendingPathComponent("route.log")
        try? "app-init".write(to: file, atomically: true, encoding: .utf8)
        Task {
            var draftID: UUID?
            var typed = false
            var last = ""
            let sample = String(repeating: "texto longo\n", count: 48) + "fim"
            var trace = ""
            for _ in 0..<2400 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                    .flatMap { $0.windows }.filter { $0.isKeyWindow }
                for window in windows where !(window.gestureRecognizers ?? []).contains(where: { $0 is TouchTrace }) {
                    let trace = TouchTrace(target: nil, action: nil)
                    trace.cancelsTouchesInView = false
                    trace.delaysTouchesBegan = false
                    trace.delaysTouchesEnded = false
                    window.addGestureRecognizer(trace)
                }
                let nodes = windows.flatMap { descendants($0) }
                let covered = nodes.contains { $0.accessibilityIdentifier == "QuickDraftPrivacyCover" }
                let editors = nodes.compactMap { $0 as? UITextView }.filter { $0.accessibilityIdentifier == "QuickTweetEditor" }
                let request = QuickRoute.shared.entry
                let active = UIApplication.shared.applicationState == .active
                var line = "pid=\(ProcessInfo.processInfo.processIdentifier) windows=\(windows.count) requests=\(requests) active=\(active) widget=\(request?.origin == .widget) editors=\(editors.count) home=\(homeLoaded) covered=\(covered)"
                if cancelled { line += " cancelAction=true" }
                line += " touches=\(touches) target=\(target)"
                if let view = editors.first, let entry = request, let range = view.selectedTextRange {
                    if draftID == nil { draftID = entry.id }
                    let caret = view.caretRect(for: range.end)
                    let visible = view.bounds.intersects(caret) && view.window != nil && view.bounds.height > 0
                    line += " focused=\(view.isFirstResponder) visible=\(visible) same=\(draftID == entry.id)"
                    if typed { line += " kept=\(view.text == sample)" }
                    if typed && active && view.isFirstResponder && visible && view.text == sample &&
                        entry.id == draftID && entry.origin == .widget && !homeLoaded && editors.count == 1 {
                        let label = "Quick route \(requests)"
                        if view.accessibilityLabel != label { view.accessibilityLabel = label }
                    }
                    if active && !typed && view.isFirstResponder && visible {
                        view.insertText(sample)
                        typed = true
                    }
                }
                if last != line {
                    last = line
                    trace += line + "\n"
                    try? trace.write(to: file, atomically: true, encoding: .utf8)
                }
            }
        }
    }

    static func descendants(_ view: UIView) -> [UIView] {
        [view] + view.subviews.flatMap { descendants($0) }
    }
}

import WebKit

@MainActor
enum TimelineRuntime {
    static func install(on controller: WKUserContentController, options: String) {
        let start = PlaybackScript.source + "\n" + TimelineScript.source + "\nwindow.__classicTimeline?.update(\(options));"
        let end = MediaPageScript.source + "\n" + ClassicPageScript.source
            + "\nwindow.__TWITTER_CLASSIC__?.update(\(options),false);"
        controller.addUserScript(WKUserScript(source: IndicatorScript.source, injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true, in: .defaultClient))
        controller.addUserScript(WKUserScript(source: HeaderScript.source, injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true, in: .defaultClient))
        controller.addUserScript(WKUserScript(source: start, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: end, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        var reading = BatchScript.source + "\n" + ReadingScript.source + "\n" + NavigationScript.source
        #if DEBUG
        reading = "window.classicDevelopment=true;\n" + reading
        print("[Timeline] installed documentStart and documentEnd hooks")
        #endif
        controller.addUserScript(WKUserScript(source: reading, injectionTime: .atDocumentEnd,
                                              forMainFrameOnly: true, in: .defaultClient))
    }

    // WKContentWorld.page owns the response hook. The isolated reader cannot access its JS variables.
    static func received(in page: WKWebView, owner: String) async -> [String: Any]? {
        guard page.url?.scheme == "https", page.url?.path == "/home",
              ["x.com","twitter.com","www.x.com","www.twitter.com"].contains(page.url?.host ?? "") else { return nil }
        let raw: Any? = await withCheckedContinuation { continuation in
            page.evaluateJavaScript("window.__classicTimeline?.batch() ?? null", in: nil, in: .page) {
                continuation.resume(returning: try? $0.get())
            }
        }
        guard let value = raw as? [String: Any], value["owner"] as? String == owner,
              let rows = value["tweets"] as? [[String: Any]], rows.count <= 250 else { return nil }
        return value
    }
}

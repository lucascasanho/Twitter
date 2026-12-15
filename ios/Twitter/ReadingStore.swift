import SwiftUI
import WebKit

struct ReadingSelection: Identifiable {
    let id = UUID()
    let feed: ReadingCache.Update
    let target: String
}

// Serial access keeps writes in the order received, even across navigation.
private final class ReadingDisk: @unchecked Sendable {
    let queue = DispatchQueue(label: "social.espelunca.twitter.reading", qos: .utility)
    private var cache: ReadingCache?
    private let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(ReadingCache.timeline + ".json")

    func update(_ action: String, owner: String, data: Data?) -> ReadingCache.Update? {
        dispatchPrecondition(condition: .onQueue(queue))
        if cache == nil {
            cache = (try? JSONDecoder().decode(ReadingCache.self, from: Data(contentsOf: url))) ?? ReadingCache()
        }
        if action == "clear" {
            cache = ReadingCache()
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        if action != "save" { cache?.expire() }
        if action == "read" {
            _ = cache?.select(owner)
        } else if action == "save", let data,
                  let input = try? JSONDecoder().decode(ReadingCache.Update.self, from: data), input.owner == owner {
            cache?.merge(input)
        }
        if action == "save" || action == "read" || action == "current" && cache?.feeds.isEmpty == true {
            do {
                let folder = url.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let bytes = try JSONEncoder().encode(cache)
                try bytes.write(to: url, options: [.atomic, .completeFileProtection])
                var file = url
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try file.setResourceValues(values)
            } catch {
                // Keep the in-memory copy usable if the device is locked or full.
            }
        }
        guard let current = cache?.current, owner.isEmpty || current == owner else { return nil }
        return cache?.feeds.first { $0.owner == current }
    }
}

@MainActor
final class ReadingStore: NSObject, ObservableObject, WKScriptMessageHandlerWithReply {
    @Published var selection: ReadingSelection?
    @Published private(set) var preview: [ReadingCache.Tweet] = []
    private var waitingFor: String?
    @Published private(set) var available: String?
    private let disk = ReadingDisk()
    let reader = HomeReader()
    weak var view: WKWebView?

    override init() {
        super.init()
        perform("current")
    }

    func openLast() { perform("open") }
    func clear() {
        view?.evaluateJavaScript("window.classicReading?.clear()", in: nil, in: .defaultClient, completionHandler: nil)
        perform("clear")
    }

    private func perform(_ action: String, owner: String = "", target: String? = nil, data: Data? = nil,
                         reply: ((Any?, String?) -> Void)? = nil) {
        if action == "clear" || action == "read" && available != owner {
            preview = []
            selection = nil
            available = nil
        }
        disk.queue.async { [disk] in
            let feed = disk.update(action, owner: owner, data: data)
            DispatchQueue.main.async { [weak self] in
                guard let self else { reply?(nil, nil); return }
                if self.available != feed?.owner { self.available = feed?.owner }
                if action == "read", let feed {
                    if self.waitingFor == owner {
                        let position = feed.tweets.firstIndex { $0.id == feed.anchor.id } ?? 0
                        self.preview = Array(feed.tweets.dropFirst(position).prefix(4))
                        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                            guard self?.waitingFor == owner else { return }
                            self?.preview = []
                        }
                    }
                    var state: [String: Any] = [
                        "anchor": (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(feed.anchor))) ?? NSNull(),
                        "head": ["id": feed.head.id, "time": feed.head.time] as [String: Any]
                    ]
                    if let gap = feed.gap { state["gap"] = ["id": gap.id, "time": gap.time] as [String: Any] }
                    reply?(state, nil)
                } else if action == "open", let feed, !feed.tweets.isEmpty,
                          target == nil || feed.tweets.contains(where: { $0.id == target }) {
                    self.selection = ReadingSelection(feed: feed, target: target ?? feed.anchor.id)
                    reply?(true, nil)
                } else { reply?(false, nil) }
            }
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        let origin = message.frameInfo.securityOrigin
        guard message.frameInfo.isMainFrame, origin.protocol == "https", origin.port == 0 || origin.port == 443,
              ["x.com","www.x.com","twitter.com","www.twitter.com"].contains(origin.host),
              message.webView === view, view?.url?.host == origin.host,
              let body = message.body as? [String: Any], let action = body["action"] as? String else {
            replyHandler(false, nil)
            return
        }
        if action == "clear" || action == "loaded" {
            waitingFor = nil
            preview = []
            if action == "clear" { reader.stop(); perform(action, reply: replyHandler) } else { replyHandler(true, nil) }
            return
        }
        guard ["read","save","open","sample","received"].contains(action), let owner = body["owner"] as? String, ReadingCache.valid(owner) else {
            replyHandler(false, nil)
            return
        }
        if action == "received", let page = view {
            Task { @MainActor in
                let batch = await TimelineRuntime.received(in: page, owner: owner)
                if let batch, page === view { replyHandler(batch, nil) }
                else { replyHandler(false, nil) }
            }
            return
        }
        if action == "sample" {
            guard view?.url?.path == "/home" else { replyHandler(false, nil); return }
            let extended = body["extended"] as? Bool == true
            Task { @MainActor in
                let result = await reader.sample(owner: owner, extended: extended)
                replyHandler(result, nil)
            }
            return
        }
        if action == "read" { reader.stop(); waitingFor = (body["empty"] as? Bool == true) ? owner : nil }
        let data = action == "save" ? try? JSONSerialization.data(withJSONObject: body) : nil
        perform(action, owner: owner, target: body["id"] as? String, data: data, reply: replyHandler)
    }
}

struct CachedReadingView: View {
    let selection: ReadingSelection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                List(selection.feed.tweets) { tweet in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: tweet.author).font(.headline)
                        Text(Date(timeIntervalSince1970: tweet.time / 1000), format: .dateTime.day().month().year().hour().minute())
                            .font(.caption).foregroundStyle(.secondary)
                        if tweet.text.isEmpty {
                            Text("Sem texto armazenado").foregroundStyle(.secondary)
                        } else {
                            Text(verbatim: tweet.text).textSelection(.enabled)
                        }
                    }
                    .padding(.vertical, 5)
                    .id(tweet.id)
                }
                .listStyle(.plain)
                .onAppear { reader.scrollTo(selection.target, anchor: .top) }
            }
            .navigationTitle("Leitura local · @" + selection.feed.owner)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fechar") { dismiss() } }
        }
    }
}

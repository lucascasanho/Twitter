import Foundation
import CryptoKit

enum Inbox: String, CaseIterable, Codable {
    case activity, messages

    var url: URL {
        URL(string: self == .activity ? "https://x.com/notifications" : "https://x.com/messages")!
    }

    var identifier: String { "twitter.unread." + rawValue }

    var title: String { self == .activity ? "Atividade no Twitter" : "Mensagens do Twitter" }

    func summary(_ count: Int) -> String {
        switch self {
        case .activity: return count == 1 ? "Você tem uma notificação." : "Você tem \(count) notificações."
        case .messages: return count == 1 ? "Você tem uma mensagem não lida." : "Você tem \(count) mensagens não lidas."
        }
    }
}

struct NotificationPreferences: Codable, Equatable {
    var enabled = false
    var activity = true
    var messages = true
    var alerts = true
    var sound = true
    var badge = true
    var background = false
    private var detailOptions: DetailOptions?
    var details: DetailOptions {
        get { detailOptions ?? DetailOptions() }
        set { detailOptions = newValue }
    }

    func includes(_ inbox: Inbox) -> Bool {
        enabled && (inbox == .activity ? activity : messages)
    }
}

struct UnreadState: Codable, Equatable {
    private(set) var account: String?
    private(set) var counts: [Inbox: Int] = [:]

    init() {}

    init?(snapshot: Any?) {
        guard let body = snapshot as? [String: Any] else { return nil }
        if let owner = body["owner"] as? String, Interaction.handle(owner) { account = Interaction.digest(owner.lowercased()) }
        if body["logout"] as? Bool == true { return }
        for inbox in Inbox.allCases {
            if let n = body[inbox.rawValue] as? Int, (0...9999).contains(n) {
                counts[inbox] = n
            }
        }
        if counts.isEmpty && account == nil { return nil }
    }

    func total(for preferences: NotificationPreferences) -> Int {
        return counts.reduce(0) { $0 + (preferences.includes($1.key) ? $1.value : 0) }
    }

    func badge(for preferences: NotificationPreferences) -> Int {
        preferences.badge ? total(for: preferences) : 0
    }

    // Missing controls are unknown. Only a signed-out snapshot clears both baselines.
    mutating func merge(_ snapshot: UnreadState, preferences: NotificationPreferences) -> [Inbox] {
        if (snapshot.counts.isEmpty && snapshot.account == nil) || !preferences.enabled {
            counts.removeAll()
            account = nil
            return []
        }
        if let owner = snapshot.account, account != owner { counts.removeAll(); account = owner }
        var increased: [Inbox] = []
        for (inbox, value) in snapshot.counts {
            let old = counts.updateValue(value, forKey: inbox)
            if let old, value > old, preferences.alerts, preferences.includes(inbox) {
                increased.append(inbox)
            }
        }
        return increased
    }
}

struct DetailOptions: Codable, Equatable {
    var muted = Set<Interaction.Kind>()
    var preview = false
    var privatePreview = false
    var grouped = true
    var fallback = false
}

struct Interaction {
    enum Kind: String, Codable, CaseIterable {
        case follow, request, reply, mention, like, retweet, quote, message, reaction, tweet

        var inbox: Inbox { self == .message || self == .reaction ? .messages : .activity }
        var label: String {
            switch self {
            case .follow: return "Novo seguidor"
            case .request: return "Solicitação para seguir"
            case .reply: return "Resposta"
            case .mention: return "Menção"
            case .like: return "Curtida"
            case .retweet: return "Retweet"
            case .quote: return "Tweet citado"
            case .message: return "Mensagem"
            case .reaction: return "Reação à mensagem"
            case .tweet: return "Novo tweet"
            }
        }
    }
    let kind: Kind
    let account: String
    let owner: String
    let actor: String
    let profile: String
    let path: String
    let excerpt: String
    let id: String

    static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    static func handle(_ value: String) -> Bool {
        value.range(of: #"^[A-Za-z0-9_]{1,15}\z"#, options: .regularExpression) != nil
    }
    static func valid(_ path: String, kind: Kind) -> Bool {
        let pattern: String
        switch kind {
        case .message, .reaction: pattern = #"^/(?:messages|i/chat)/[0-9]{1,24}(?:-[0-9]{1,24})?\z"#
        case .follow, .request: pattern = #"^/[A-Za-z0-9_]{1,15}/?\z"#
        default: pattern = #"^/[A-Za-z0-9_]{1,15}/status/[0-9]{1,22}\z"#
        }
        return path.range(of: pattern, options: .regularExpression) != nil
    }
    init?(_ entry: [String: Any], options: DetailOptions) {
        guard let type = entry["type"] as? String, let kind = Kind(rawValue: type),
              let owner = entry["owner"] as? String, Self.handle(owner),
              let handle = entry["handle"] as? String, Self.handle(handle),
              let path = entry["path"] as? String, Self.valid(path, kind: kind),
              let stamp = entry["stamp"] as? String, !stamp.isEmpty, stamp.count <= 96 else { return nil }
        self.kind = kind
        self.owner = owner
        account = Self.digest(owner.lowercased())
        self.path = path
        profile = "/" + handle
        let name = String((entry["name"] as? String ?? "").prefix(80)).replacingOccurrences(of: "\n", with: " ")
        let others = entry["others"] as? Int ?? 0
        actor = (name.isEmpty ? "" : name + " ") + "@" + handle + (others > 0 ? " e mais \(others)" : "")
        let allow = kind.inbox == .messages ? options.privatePreview : options.preview
        excerpt = allow ? String((entry["excerpt"] as? String ?? "").prefix(300)) : ""
        id = "twitter.event." + Self.digest([account, type, handle.lowercased(), path, stamp].joined(separator: "|"))
    }
}

struct InteractionHistory: Codable {
    private(set) var seen: [String] = []

    mutating func accept(_ event: Interaction, account: String?, baseline: Bool, preferences: NotificationPreferences) -> Bool {
        guard event.account == account, !seen.contains(event.id) else { return false }
        seen.append(event.id)
        if seen.count > 800 { seen.removeFirst(seen.count - 800) }
        return !baseline && preferences.alerts && preferences.includes(event.kind.inbox) &&
            !preferences.details.muted.contains(event.kind)
    }
}

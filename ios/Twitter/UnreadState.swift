import Foundation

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

    func includes(_ inbox: Inbox) -> Bool {
        enabled && (inbox == .activity ? activity : messages)
    }
}

struct UnreadState: Codable, Equatable {
    private(set) var counts: [Inbox: Int] = [:]

    init() {}

    init?(snapshot: Any?) {
        guard let body = snapshot as? [String: Any] else { return nil }
        if body["logout"] as? Bool == true { return }
        for inbox in Inbox.allCases {
            if let n = body[inbox.rawValue] as? Int, (0...9999).contains(n) {
                counts[inbox] = n
            }
        }
        if counts.isEmpty { return nil }
    }

    func total(for preferences: NotificationPreferences) -> Int {
        return counts.reduce(0) { $0 + (preferences.includes($1.key) ? $1.value : 0) }
    }

    func badge(for preferences: NotificationPreferences) -> Int {
        preferences.badge ? total(for: preferences) : 0
    }

    // Missing controls are unknown. Only a signed-out snapshot clears both baselines.
    mutating func merge(_ snapshot: UnreadState, preferences: NotificationPreferences) -> [Inbox] {
        if snapshot.counts.isEmpty || !preferences.enabled {
            counts.removeAll()
            return []
        }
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

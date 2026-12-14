import Foundation

@main
enum UnreadTests {
    static func main() throws {
        var preferences = NotificationPreferences()
        preferences.enabled = true
        var state = UnreadState()
        func receive(_ values: [String: Any]) -> [Inbox] {
            state.merge(UnreadState(snapshot: values)!, preferences: preferences)
        }
        precondition(UnreadState(snapshot: ["activity": -1, "messages": 10000]) == nil)
        precondition(UnreadState(snapshot: ["activity": NSNull()]) == nil)
        precondition(receive(["activity": 3, "messages": 2]).isEmpty)
        precondition(state.badge(for: preferences) == 5)
        precondition(receive(["activity": 3]).isEmpty)
        precondition(state.badge(for: preferences) == 5)
        precondition(receive(["messages": 3]) == [.messages])
        precondition(receive(["activity": 0]).isEmpty)
        precondition(state.badge(for: preferences) == 3)
        let saved = try JSONEncoder().encode(state)
        state = try JSONDecoder().decode(UnreadState.self, from: saved)
        precondition(receive(["messages": 3]).isEmpty)
        preferences.messages = false
        precondition(receive(["activity": 4, "messages": 8]) == [.activity])
        precondition(state.badge(for: preferences) == 4)
        preferences.alerts = false
        precondition(receive(["activity": 7]).isEmpty)
        precondition(state.badge(for: preferences) == 7)
        preferences.badge = false
        precondition(state.badge(for: preferences) == 0)
        precondition(state.total(for: preferences) == 7)
        preferences.alerts = true
        precondition(receive(["logout": true]).isEmpty)
        precondition(state.counts.isEmpty)
        precondition(receive(["activity": 8]).isEmpty)
        preferences.enabled = false
        precondition(receive(["activity": 10]).isEmpty)
        precondition(state.counts.isEmpty)
        preferences.enabled = true
        let body: [String: Any] = ["type":"message","owner":"alice","name":"Bob","handle":"bob",
                                    "path":"/messages/12-54","excerpt":"private text","stamp":"unique"]
        let first = Interaction(body, options: preferences.details)!
        precondition(first.excerpt.isEmpty)
        preferences.details.privatePreview = true
        precondition(Interaction(body, options: preferences.details)?.excerpt == "private text")
        precondition(!Interaction.valid("//evil.com", kind: .follow))
        precondition(!Interaction.valid("/me/status/12?redirect=evil", kind: .like))
        precondition(!Interaction.valid("/messages/1", kind: .mention))
        precondition(Interaction.valid("/test/status/124", kind: .retweet))
        var disabled = InteractionHistory()
        precondition(!disabled.accept(first, account: first.account, baseline: false, preferences: preferences))
        preferences = NotificationPreferences()
        preferences.enabled = true
        precondition(!disabled.accept(first, account: first.account, baseline: false, preferences: preferences))
        var history = InteractionHistory()
        precondition(!history.accept(first, account: "wrong", baseline: false, preferences: preferences))
        precondition(history.accept(first, account: first.account, baseline: false, preferences: preferences))
        let disk = try JSONEncoder().encode(history)
        precondition(!String(decoding: disk, as: UTF8.self).contains("private text"))
        history = try JSONDecoder().decode(InteractionHistory.self, from: disk)
        precondition(!history.accept(first, account: first.account, baseline: false, preferences: preferences))
        precondition(receive(["owner":"alice","activity":1]).isEmpty)
        precondition(receive(["owner":"bob","activity":10]).isEmpty)
        precondition(receive(["owner":"bob","activity":11]) == [.activity])
        precondition(receive(["logout":true]).isEmpty && state.account == nil)
        print("Unread state, per-account event history, routing and privacy passed")
    }
}

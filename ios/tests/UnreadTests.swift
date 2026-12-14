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
        print("Unread state fixtures passed")
    }
}

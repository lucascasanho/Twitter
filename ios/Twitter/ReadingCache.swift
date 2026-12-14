import Foundation

struct ReadingCache: Codable {
    struct Point: Codable {
        let id: String
        let time: Double

        var valid: Bool {
            id.range(of: #"^[0-9]{1,22}$"#, options: .regularExpression) != nil &&
                time.isFinite && time > 0 && time < 4_102_444_800_000
        }
    }

    struct Anchor: Codable {
        let id: String
        let time: Double
        let readAt: Double
        let offset: Double
        var before: String? = nil
        var after: String? = nil
        var height: Double? = nil
        var header: Double? = nil
        var hidden: Double? = nil
    }

    struct Tweet: Codable, Identifiable {
        let id: String
        let time: Double
        let author: String
        let text: String
        var savedAt: Date? = nil
    }

    struct Update: Codable {
        let owner: String
        let anchor: Anchor
        let head: Point
        let gap: Point?
        let tweets: [Tweet]
    }

    private(set) var feeds: [Update] = []
    private(set) var current: String?
    static let timeline = "following-recent-v1"

    mutating func expire(now: Date = Date()) {
        let cutoff = now.addingTimeInterval(-7 * 86400)
        feeds = feeds.compactMap { feed in
            let last = Date(timeIntervalSince1970: feed.anchor.readAt / 1000)
            guard last >= cutoff else { return nil }
            let rows = feed.tweets.filter { ($0.savedAt ?? last) >= cutoff }
            return Update(owner: feed.owner, anchor: feed.anchor, head: feed.head, gap: feed.gap, tweets: rows)
        }
        if !feeds.contains(where: { $0.owner == current }) { current = nil }
    }

    static func valid(_ owner: String) -> Bool {
        owner.range(of: #"^[a-z0-9_]{1,15}$"#, options: .regularExpression) != nil
    }

    mutating func select(_ owner: String) -> Update? {
        guard Self.valid(owner) else { return nil }
        current = owner
        return feeds.first { $0.owner == owner }
    }

    mutating func merge(_ input: Update) {
        let mark = input.anchor
        guard current == input.owner, Self.valid(input.owner), input.head.valid,
              Point(id: mark.id, time: mark.time).valid, abs(mark.offset) < 100_000,
              mark.readAt.isFinite, input.gap?.valid != false, input.tweets.count <= 600 else { return }
        let prior = feeds.first { $0.owner == input.owner }
        var tweets = Dictionary(uniqueKeysWithValues: (prior?.tweets ?? []).map { ($0.id, $0) })
        for row in input.tweets where Point(id: row.id, time: row.time).valid {
            guard row.text.utf8.count <= 12_000, row.author.utf8.count <= 560 else { continue }
            var copy = row
            copy.savedAt = Date()
            tweets[row.id] = copy
        }
        let ordered = tweets.values.sorted {
            if $0.time != $1.time { return $0.time > $1.time }
            if $0.id.count != $1.id.count { return $0.id.count > $1.id.count }
            return $0.id > $1.id
        }
        // Keep the newest rows and a neighborhood of the reading position.
        let position = ordered.firstIndex { $0.id == mark.id } ?? 0
        let start = max(0, min(position - 40, ordered.count - 80))
        let end = min(ordered.count, start + 80)
        let retained = ordered.enumerated().filter { $0.offset < 220 || (start..<end).contains($0.offset) }.map(\.element)
        feeds.removeAll { $0.owner == input.owner }
        feeds.insert(Update(owner: input.owner, anchor: mark, head: input.head, gap: input.gap, tweets: retained), at: 0)
        feeds = Array(feeds.prefix(3))
    }
}

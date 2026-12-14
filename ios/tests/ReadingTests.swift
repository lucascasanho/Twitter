import Foundation

@main
struct ReadingTests {
    static func main() throws {
        var cache = ReadingCache()
        func batch(_ owner: String, _ start: Int, _ count: Int) -> ReadingCache.Update {
            let tweets = (start..<(start+count)).map { i in
                ReadingCache.Tweet(id: String(i), time: Double(i), author: owner, text: "Tweet \(i)")
            }
            return ReadingCache.Update(owner: owner,
                anchor: ReadingCache.Anchor(id: "6", time: 6, readAt: 400, offset: -13.5),
                head: ReadingCache.Point(id: "900", time: 900),
                gap: ReadingCache.Point(id: "120", time: 120), tweets: tweets)
        }
        precondition(cache.select("first") == nil)
        cache.merge(batch("first", 1, 500))
        cache.merge(batch("first", 400, 501))
        let data = try JSONEncoder().encode(cache)
        cache = try JSONDecoder().decode(ReadingCache.self, from: data)
        let feed = cache.select("first")!
        precondition(feed.anchor.offset == -13.5 && feed.gap?.id == "120")
        precondition(feed.tweets.count == 300 && feed.tweets.first?.id == "900")
        precondition(feed.tweets.contains { $0.id == "6" })
        precondition(Set(feed.tweets.map(\.id)).count == 300)
        precondition(cache.select("second") == nil)
        cache.merge(batch("first", 920, 5))
        cache.merge(batch("second", 7, 6))
        precondition(cache.select("second")!.tweets.allSatisfy { $0.author == "second" })
        precondition(cache.select("first")!.tweets.first?.id == "900")
        precondition(cache.select("invalid/path") == nil)
        for owner in ["third", "fourth"] {
            _ = cache.select(owner)
            cache.merge(batch(owner, 1, 4))
        }
        precondition(cache.feeds.count == 3 && cache.select("first") == nil)
        cache.expire()
        precondition(cache.feeds.isEmpty && cache.current == nil)
    }
}

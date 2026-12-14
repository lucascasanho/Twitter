import Foundation
@main
struct ReviewDiffTests {
    static func main() {
        for (a,b) in [("Esse é um texto de teste", "Este é um texto de teste."),
                      ("oi 👨‍👩‍👧‍👦 @ana\n#olá", "Oi! 👨‍👩‍👧‍👦 @ana\n#olá"),
                      ("👩🏽‍💻 olha https://x.com/a", "👩🏽‍💻 veja https://x.com/a"),
                      ("", "Olá"), ("igual", "igual"), ("é", "e\u{301}")] {
            let change = ReviewDiff(a,b)!
            precondition(change.runs.filter { $0.kind != .insert }.map(\.text).joined() == a)
            precondition(change.runs.filter { $0.kind != .remove }.map(\.text).joined() == b)
            precondition((0...100).contains(change.percent))
        }
        precondition(ReviewDiff("a","b")!.percent == 100)
        precondition(ReviewDiff("👩🏽‍💻","👩🏽‍💻")!.percent == 0)
        precondition(ReviewDiff("ok","ok!")!.percent == 20)
    }
}

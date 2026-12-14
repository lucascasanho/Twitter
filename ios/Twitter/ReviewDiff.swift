import Foundation

struct ReviewDiff: Sendable {
    enum Kind: Sendable { case keep, insert, remove }
    struct Run: Sendable {
        let kind: Kind
        var text: String
    }
    let runs: [Run]
    let percent: Int

    private static func tokens(_ value: String) -> [String] {
        var result: [String] = []
        var word = ""
        for c in value {
            if c.isLetter || c.isNumber { word.append(c); continue }
            if !word.isEmpty { result.append(word); word = "" }
            result.append(String(c))
        }
        if !word.isEmpty { result.append(word) }
        return result
    }

    init?(_ original: String, _ proposal: String) {
        // Bound the worst-case edit distance for long-form accounts.
        guard original.utf16.count + proposal.utf16.count <= 6000 else { return nil }
        let a = Self.tokens(original), b = Self.tokens(proposal)
        guard a.count + b.count <= 1800 else { return nil }
        let changes = b.difference(from: a)
        var deleted = Set<Int>(), added = Set<Int>()
        for change in changes {
            switch change {
            case .remove(let index, _, _): deleted.insert(index)
            case .insert(let index, _, _): added.insert(index)
            }
        }
        var parts: [Run] = []
        var i = 0, j = 0, edits = 0
        func append(_ kind: Kind, _ token: String) {
            if kind != .keep { edits += token.count }
            if parts.last?.kind == kind { parts[parts.count - 1].text += token }
            else { parts.append(Run(kind: kind, text: token)) }
        }
        while i < a.count || j < b.count {
            if deleted.contains(i) { append(.remove, a[i]); i += 1 }
            else if added.contains(j) { append(.insert, b[j]); j += 1 }
            else {
                guard i < a.count, j < b.count, a[i] == b[j] else { return nil }
                append(.keep, a[i]); i += 1; j += 1
            }
        }
        runs = parts
        percent = Int((100.0 * Double(edits) / Double(max(1, original.count + proposal.count))).rounded())
    }
}

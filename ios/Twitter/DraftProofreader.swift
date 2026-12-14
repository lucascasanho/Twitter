import Foundation

enum DraftProofreader {
    // Never run a dictionary over a URL, e-mail, mention, hashtag or code span.
    private static let tokens = try! NSRegularExpression(
        pattern: #"(?i)(?:https?://|www\.)\S+|[\w.+-]+@[\w.-]+\.\w+|(?:[\p{L}\d-]+\.)+[a-z]{2,}(?:/\S*)?|[@#][\p{L}\p{M}\d_]+|\x60[^\x60\n]*\x60|\p{L}[\p{L}\p{M}]*|\d+(?:[.,:]\d+)*|[ \t]+|[\s\S]"#)
    private static let common = [
        "voce":"você", "voces":"vocês", "nao":"não", "tambem":"também", "ninguem":"ninguém",
        "ja":"já", "sera":"será", "estao":"estão", "entao":"então", "ate":"até", "so":"só",
        "facil":"fácil", "dificil":"difícil", "amanha":"amanhã", "otimo":"ótimo", "otima":"ótima",
        "possivel":"possível", "incrivel":"incrível", "portugues":"português", "ola":"olá",
        "parabens":"parabéns", "obrigatorio":"obrigatório", "concerteza":"com certeza",
        "excessao":"exceção", "excecao":"exceção", "ancioso":"ansioso", "anciosa":"ansiosa",
        "derrepente":"de repente", "atravez":"através", "havera":"haverá", "vc":"você", "vcs":"vocês"
    ]

    static func suggest(_ draft: String, guess: (String) -> String?) -> String {
        let source = draft as NSString
        var output = ""
        var sentenceStart = true
        var space = false
        for token in tokens.matches(in: draft, range: NSRange(location: 0, length: source.length)) {
            let part = source.substring(with: token.range)
            if part == "\n" || part == "\r" {
                output += part
                space = false
                sentenceStart = true
                continue
            }
            if part.first == " " || part.first == "\t" { space = true; continue }
            let punctuation = part.count == 1 && ",.!?;:".contains(part)
            if !punctuation && !output.isEmpty && output.last != "\n" && output.last != "\r" {
                let separator = output.last.map { ",!?;".contains($0) } ?? false
                if space || (separator && part.first?.isLetter == true) { output += " " }
            }
            space = false
            var replacement = part
            if part.allSatisfy(\.isLetter) {
                let lower = part.lowercased()
                let capitalized = part == lower.prefix(1).uppercased() + lower.dropFirst()
                let normalCase = part == lower || capitalized
                if normalCase, let known = common[lower] {
                    replacement = known
                } else if part == lower && (4...36).contains(part.count),
                          let candidate = guess(part)?.lowercased(), candidate.allSatisfy(\.isLetter),
                          closeEnough(lower, candidate) {
                    replacement = candidate
                }
                if normalCase && (sentenceStart || capitalized) {
                    replacement = replacement.prefix(1).uppercased() + replacement.dropFirst()
                }
            }
            output += replacement
            if [".","!","?"].contains(part) { sentenceStart = true }
            else if !["\"","“","(","'"].contains(part) { sentenceStart = false }
        }
        return output
    }

    // A single insertion, removal, substitution or transposition, ignoring accents.
    private static func closeEnough(_ a: String, _ b: String) -> Bool {
        func letters(_ s: String) -> [Character] {
            Array(s.folding(options: .diacriticInsensitive, locale: Locale(identifier: "pt_BR")))
        }
        let x = letters(a), y = letters(b)
        guard abs(x.count - y.count) <= 1 else { return false }
        let i = zip(x, y).prefix(while: { $0.0 == $0.1 }).count
        if i == min(x.count,y.count) { return true }
        if x.count != y.count {
            return x.dropFirst(i + (x.count > y.count ? 1 : 0)).elementsEqual(y.dropFirst(i + (y.count > x.count ? 1 : 0)))
        }
        if x.dropFirst(i+1).elementsEqual(y.dropFirst(i+1)) { return true }
        return i+1 < x.count && x[i] == y[i+1] && x[i+1] == y[i] && x.dropFirst(i+2).elementsEqual(y.dropFirst(i+2))
    }
}

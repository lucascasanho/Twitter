import AppIntents
import SwiftUI

enum TweetAction: String, AppEnum {
    case write, media, resume, review, shorten, save
    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Ação do tweet")
    static var caseDisplayRepresentations: [TweetAction: DisplayRepresentation] = [
        .write: "Novo Tweet", .media: "Tweet com mídia", .resume: "Continuar rascunho",
        .review: "Revisar com Grok", .shorten: "Encurtar com Grok", .save: "Salvar rascunho"
    ]
}

struct QuickEntry: Identifiable {
    let id = UUID()
    var action: TweetAction
    var text: String
}

@MainActor
final class QuickRoute: ObservableObject {
    static let shared = QuickRoute()
    @Published var entry: QuickEntry?
    @Published var occupied = false

    func open(_ action: TweetAction, text: String = "") {
        guard entry == nil else { occupied = true; return }
        entry = QuickEntry(action: action, text: text)
    }

    func link(_ url: URL) {
        guard url.scheme == "espeluncatwitter", url.host == "compose", url.query == nil,
              url.fragment == nil, url.user == nil, url.password == nil, url.port == nil,
              let action = TweetAction(rawValue: url.lastPathComponent), url.path == "/" + action.rawValue else { return }
        open(action)
    }
}

@available(iOS 18.0, *)
struct OpenTweetControl: OpenIntent {
    static var title: LocalizedStringResource = "Novo Tweet"
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @Parameter(title: "Destino") var target: TweetAction
    init() {}
    init(target: TweetAction) { self.target = target }
    @MainActor func perform() async throws -> some IntentResult {
        QuickRoute.shared.open(target)
        return .result()
    }
}

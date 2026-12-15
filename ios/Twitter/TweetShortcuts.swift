import AppIntents

struct NewTweetIntent: AppIntent {
    static var title: LocalizedStringResource = "Abrir compositor rápido"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @MainActor func perform() async throws -> some IntentResult {
        QuickRoute.shared.open(.write, origin: .shortcut)
        return .result()
    }
}

struct PrepareTweetIntent: AppIntent {
    static var title: LocalizedStringResource = "Preparar tweet para publicação"
    static var description = IntentDescription("Recebe texto, ditado ou link. Confira e confirme no X. Nunca publica em segundo plano.")
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @Parameter(title: "Texto ou link", requestValueDialog: "O que você quer tweetar?") var text: String
    @Parameter(title: "Ação", default: .write) var action: TweetAction

    @MainActor func perform() async throws -> some IntentResult {
        QuickRoute.shared.open(action, text: text, origin: .shortcut)
        return .result()
    }
}

struct ContinueTweetIntent: AppIntent {
    static var title: LocalizedStringResource = "Continuar rascunho"
    static var openAppWhenRun = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    @MainActor func perform() async throws -> some IntentResult {
        QuickRoute.shared.open(.resume, origin: .shortcut)
        return .result()
    }
}

struct TweetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewTweetIntent(), phrases: ["Novo tweet no \(.applicationName)"],
                    shortTitle: "Novo Tweet", systemImageName: "square.and.pencil")
        AppShortcut(intent: PrepareTweetIntent(), phrases: ["Ditar tweet no \(.applicationName)", "Preparar tweet no \(.applicationName)"],
                    shortTitle: "Preparar tweet", systemImageName: "mic")
        AppShortcut(intent: ContinueTweetIntent(), phrases: ["Continuar rascunho no \(.applicationName)"],
                    shortTitle: "Continuar rascunho", systemImageName: "doc.text")
    }
}

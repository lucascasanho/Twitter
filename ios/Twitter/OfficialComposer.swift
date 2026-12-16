import SwiftUI
import WebKit

/// All entry points use the same official editor and the default website store.
@MainActor
final class PublishSession: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler {
    @Published var hint = "Abrindo o compositor do X…"
    @Published var busy = false
    @Published var transferred = false
    @Published var attempted = false
    @Published var sent = false
    @Published var failed = false
    weak var view: WKWebView?
    let review = ReviewModel()
    private let url = URL(string: "https://x.com/compose/post")!

    func open() {
        guard !attempted && !transferred && !busy else { return }
        failed = false
        view?.load(URLRequest(url: url, timeoutInterval: 25))
    }

    func transfer(_ draft: TweetDraft) {
        guard !transferred && !attempted && !busy && draft.valid, let view,
              view.url?.host == "x.com", view.url?.scheme == "https",
              ["/compose/post","/compose/tweet"].contains(view.url?.path ?? "") else {
            hint = "Abra o compositor vazio no X e confira a conta."
            return
        }
        busy = true
        Task {
            let bytes = await Task.detached { draft.data?.base64EncodedString() ?? "" }.value
            guard self.view === view, !attempted else { busy = false; return }
            view.callAsyncJavaScript("return await window.classicPublish?.insert(value,bytes,mime)",
                                     arguments: ["value": draft.text, "bytes": bytes, "mime": draft.mime ?? ""],
                                     in: nil, in: .defaultClient) { result in
                self.busy = false
                guard !self.attempted else { return }
                switch try? result.get() as? String {
                case "inserted":
                    self.transferred = true
                    self.hint = "Confira texto, conta e anexos. Toque em Tweetar no site para publicar."
                case "verifyMedia":
                    self.transferred = true
                    self.hint = "Confira se o anexo apareceu e aguarde o envio da mídia antes de tweetar."
                case "media":
                    self.transferred = true
                    self.hint = "Adicione o anexo pelo controle de mídia do X. Confira o texto."
                default:
                    self.hint = "Não confirmei a inserção. Confira o editor e a conexão. O original continua salvo nesta janela."
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        review.bind(webView, ready: false)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !attempted else { return }
        review.refreshAvailability(in: webView)
        if webView.url?.path.contains("login") == true || webView.url?.path.hasPrefix("/i/flow") == true {
            hint = "Entre pela página oficial. Nenhum tweet foi enviado pelo app."
        } else {
            hint = "Confira a conta e toque em Inserir. A publicação depende do botão final do X."
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if !attempted && (error as? URLError)?.code == .cancelled && !webView.isLoading {
            review.refreshAvailability(in: webView)
        }
        failure(error)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failure(error)
    }
    private func failure(_ error: Error) {
        guard (error as? URLError)?.code != .cancelled else { return }
        failed = !attempted && !transferred
        hint = attempted ? "Resultado incerto. Confira seu perfil antes de repetir." : "Falha ao abrir o X. Confira a conexão. O rascunho permanece disponível."
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        failure(URLError(.networkConnectionLost))
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.webView === view, message.frameInfo.isMainFrame, origin.host == "x.com",
              origin.protocol == "https", origin.port == 0 || origin.port == 443,
              view?.url?.host == origin.host, !sent else { return }
        if message.name == "review", let body = message.body as? [String: Any], let view {
            review.receive(body, from: view)
            return
        }
        guard let state = (message.body as? [String: String])?["state"] else { return }
        switch state {
        case "sending": attempted = true; hint = "Aguardando confirmação do X…"
        case "sent" where attempted: sent = true; hint = "Tweet enviado. O X confirmou a publicação."
        case "offline": hint = "Sem conexão. O rascunho continua disponível."
        case "limit": hint = "Limite do X atingido. Confira seu perfil antes de tentar mais tarde."
        case "uncertain": hint = "Sem confirmação. Verifique seu perfil antes de repetir."
        default: break
        }
    }
}

private struct PublishPage: UIViewRepresentable {
    let session: PublishSession
    func makeUIView(context: Context) -> KeyboardPage {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.mediaTypesRequiringUserActionForPlayback = .all
        let controller = config.userContentController
        controller.add(session, contentWorld: .defaultClient, name: "publish")
        controller.add(session, contentWorld: .defaultClient, name: "review")
        controller.addUserScript(WKUserScript(source: ComposerScript.source, injectionTime: .atDocumentEnd,
                                              forMainFrameOnly: true, in: .defaultClient))
        controller.addUserScript(WKUserScript(source: HeaderScript.source, injectionTime: .atDocumentStart,
                                               forMainFrameOnly: true, in: .defaultClient))
        controller.addUserScript(WKUserScript(source: PublishScript.source, injectionTime: .atDocumentStart,
                                               forMainFrameOnly: true, in: .defaultClient))
        controller.addUserScript(WKUserScript(source: PlaybackScript.source + "\n" + TimelineScript.source,
                                               injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: ClassicPageScript.source,
                                               injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = session
        web.isOpaque = false
        web.backgroundColor = .systemBackground
        session.view = web
        session.open()
        return KeyboardPage(web)
    }
    func updateUIView(_ page: KeyboardPage, context: Context) {}
    static func dismantleUIView(_ page: KeyboardPage, coordinator: ()) {
        let web = page.web
        web.stopLoading()
        web.configuration.userContentController.removeScriptMessageHandler(forName: "publish", contentWorld: .defaultClient)
        web.configuration.userContentController.removeScriptMessageHandler(forName: "review", contentWorld: .defaultClient)
        web.navigationDelegate = nil
    }
}

struct OfficialComposer: View {
    let draft: TweetDraft
    let finished: (Bool) -> Void
    @StateObject private var session = PublishSession()
    @State private var warn = false

    var body: some View {
        NavigationStack {
            PublishPage(session: session)
                .ignoresSafeArea(.keyboard, edges: .bottom)
                .modifier(ReviewControls(review: session.review, blocked: session.attempted))
                .safeAreaInset(edge: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(session.hint).font(.footnote)
                        if !session.attempted && !session.transferred {
                            HStack {
                                if session.failed {
                                    Button("Tentar novamente") { session.open() }
                                } else if !draft.empty {
                                    Button(draft.data == nil ? "Inserir texto" : "Inserir texto e mídia no X") {
                                        session.transfer(draft)
                                    }.disabled(session.busy)
                                }
                                if !draft.text.isEmpty {
                                    Button("Copiar texto") {
                                        UIPasteboard.general.setItems([["public.utf8-plain-text": draft.text]],
                                            options: [.localOnly: true, .expirationDate: Date(timeIntervalSinceNow: 300)])
                                    }
                                }
                            }.buttonStyle(.bordered)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(.bar)
                }
                .navigationTitle("Confirmar tweet").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(session.sent ? "Concluir" : "Voltar") {
                            if session.sent { finished(true) } else { warn = true }
                        }
                    }
                }
                .confirmationDialog("Alterações feitas somente no site podem ser perdidas. Se já tentou publicar, confira o perfil antes de repetir.",
                                    isPresented: $warn, titleVisibility: .visible) {
                    Button("Voltar ao rascunho") { finished(false) }
                    Button("Cancelar", role: .cancel) {}
                }
        }
        .onChange(of: session.sent) { sent in
            if sent {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                UIAccessibility.post(notification: .announcement, argument: "Tweet enviado")
                finished(true)
            }
        }
        .interactiveDismissDisabled()
    }
}

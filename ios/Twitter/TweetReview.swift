import SwiftUI
import WebKit

@MainActor
final class ReviewModel: ObservableObject {
    @Published var presented = false
    @Published var text = ""
    @Published var error: String?
    @Published var applying = false
    private(set) var original = ""
    private var id = ""
    private weak var webView: WKWebView?

    func begin(_ body: [String: Any], in webView: WKWebView) {
        guard let id = body["id"] as? String, UUID(uuidString: id) != nil,
              let draft = body["original"] as? String, draft.utf16.count <= 50000 else { return }
        self.id = id
        self.webView = webView
        original = draft
        text = draft
        error = nil
        presented = true
    }

    func apply() {
        guard let webView, !applying else { return }
        applying = true
        let requestID = id
        webView.callAsyncJavaScript("return await window.classicReview?.apply(id,value)",
            arguments: ["id": id, "value": text], in: nil, in: .defaultClient) { [weak self] result in
            guard let self, self.id == requestID else { return }
            self.applying = false
            if (try? result.get() as? Bool) == true {
                self.presented = false
            } else {
                self.error = "Não foi possível confirmar a alteração. Copie a revisão e confira o rascunho antes de colar."
            }
        }
    }

    func clear() {
        webView?.callAsyncJavaScript("window.classicReview?.cancel(id)", arguments: ["id": id],
                                     in: nil, in: .defaultClient, completionHandler: nil)
        id = ""
        original = ""
        text = ""
        webView = nil
        applying = false
    }
}

private enum ReviewMode: String, CaseIterable {
    case proofread = "Corrigir ortografia e gramática"
    case clear = "Melhorar a clareza"
    case shorter = "Encurtar"
    case casual = "Deixar mais informal"

    func request(_ draft: String) -> String {
        """
        Revise o tweet abaixo. Objetivo: \(rawValue). Mantenha o sentido, o idioma, as menções, os links, as hashtags e os emojis. Responda só com o texto revisado, sem aspas nem explicações.

        \(draft)
        """
    }
}

struct TweetReview: View {
    @ObservedObject var model: ReviewModel
    @State private var mode = ReviewMode.proofread
    @State private var grok = false
    @State private var checked = false
    @State private var corrections: [Correction] = []

    private struct Correction: Identifiable {
        let id: NSRange
        let word: String
        let choices: [String]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $model.text)
                        .frame(minHeight: 115)
                        .autocorrectionDisabled(false)
                        .accessibilityLabel("Texto revisado")
                    if model.original != model.text {
                        DisclosureGroup("Ver original") {
                            Text(model.original).textSelection(.enabled)
                            Button("Restaurar original") { model.text = model.original }
                        }
                    }
                    Button("Verificar ortografia em português", action: check)
                        .disabled(model.text.isEmpty)
                    if checked && corrections.isEmpty {
                        Text("O corretor do iPhone não encontrou outras sugestões.").font(.footnote)
                    }
                    ForEach(corrections) { item in
                        Menu {
                            ForEach(item.choices, id: \.self) { choice in
                                Button(choice) {
                                    let draft = model.text as NSString
                                    guard NSMaxRange(item.id) <= draft.length, draft.substring(with: item.id) == item.word else { return }
                                    model.text = draft.replacingCharacters(in: item.id, with: choice)
                                }
                            }
                        } label: {
                            HStack {
                                Text(item.word).strikethrough()
                                Image(systemName: "arrow.right")
                                Text(item.choices[0])
                                Spacer()
                                Image(systemName: "chevron.down")
                            }
                        }
                    }
                } footer: {
                    Text("Toque em uma sugestão para escolher a correção. Aplicar só altera o rascunho.")
                }
                Section {
                    Picker("Ajuste", selection: $mode) {
                        ForEach(ReviewMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Button {
                        grok = true
                    } label: {
                        Label("Revisar com o Grok", systemImage: "sparkles")
                    }.disabled(model.text.isEmpty)
                    HStack {
                        PasteButton(payloadType: String.self) { values in
                            if let value = values.first, !value.isEmpty { model.text = value }
                        }
                        Text("Substituir pela resposta copiada").font(.caption)
                    }
                } header: {
                    Text("Grok")
                } footer: {
                    Text("Abra o Grok e insira o pedido para compartilhar o texto com o serviço. Selecione a resposta que deseja usar. O acesso depende da sua conta.")
                }
                if let error = model.error { Text(error).foregroundStyle(.secondary) }
                Button("Copiar revisão") { copy(model.text) }
            }
            .onChange(of: model.text) { _ in
                corrections = []
                checked = false
                model.error = nil
            }
            .navigationTitle("Revisar tweet")
            .navigationBarTitleDisplayMode(.inline)
            .disabled(model.applying)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { model.presented = false }.disabled(model.applying)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Aplicar") { model.apply() }
                        .disabled(model.applying || model.text == model.original ||
                                  model.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $grok) {
                GrokReview(request: mode.request(model.text)) { model.text = $0 }
            }
        }
        .interactiveDismissDisabled(model.applying)
    }

    private func copy(_ value: String) {
        UIPasteboard.general.setItems([["public.utf8-plain-text": value]],
                                      options: [.localOnly: true, .expirationDate: Date(timeIntervalSinceNow: 600)])
    }

    private func check() {
        let checker = UITextChecker()
        let text = model.text
        let range = NSRange(location: 0, length: text.utf16.count)
        let protected = try? NSRegularExpression(pattern: #"(?:https?://|www\.|[@#])\S+"#, options: .caseInsensitive)
        let excluded = protected?.matches(in: text, range: range).map(\.range) ?? []
        var offset = 0
        var found: [Correction] = []
        while offset < range.length && found.count < 12 {
            let miss = checker.rangeOfMisspelledWord(in: text, range: range, startingAt: offset,
                                                     wrap: false, language: "pt_BR")
            guard miss.location != NSNotFound, NSMaxRange(miss) > offset else { break }
            offset = NSMaxRange(miss)
            if excluded.contains(where: { NSIntersectionRange($0, miss).length > 0 }) { continue }
            let guesses = checker.guesses(forWordRange: miss, in: text, language: "pt_BR") ?? []
            if !guesses.isEmpty {
                found.append(Correction(id: miss, word: (text as NSString).substring(with: miss), choices: Array(guesses.prefix(5))))
            }
        }
        corrections = found
        checked = true
    }
}

private struct GrokReview: View {
    let request: String
    let use: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var web = WKWebView()
    @State private var hint = "Insira o pedido no campo vazio, confira e envie. Selecione a resposta que quiser usar."

    var body: some View {
        NavigationStack {
            GrokPage(view: web)
                .safeAreaInset(edge: .top) {
                    VStack(spacing: 8) {
                        Text(hint).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
                        HStack {
                            Button("Inserir pedido", action: insert)
                            Spacer()
                            Button("Usar seleção", action: selection)
                        }.buttonStyle(.bordered)
                    }.padding(12).background(.bar)
                }
                .navigationTitle("Grok")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Voltar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Copiar pedido") {
                            UIPasteboard.general.setItems([["public.utf8-plain-text": request]],
                                options: [.localOnly: true, .expirationDate: Date(timeIntervalSinceNow: 600)])
                            hint = "Pedido copiado. Cole no Grok e confira antes de enviar."
                        }
                    }
                }
        }
    }

    private var onGrok: Bool {
        guard let url = web.url, url.scheme == "https", url.host == "x.com", url.port == nil else { return false }
        return url.path == "/i/grok" || url.path.hasPrefix("/i/grok/")
    }

    private func insert() {
        guard onGrok else { hint = "Aguarde a abertura do Grok na sua conta."; return }
        let script = #"""
        if (location.origin !== 'https://x.com' || !/^\/i\/grok(?:\/|$)/.test(location.pathname)) return false;
        const editors = [...document.querySelectorAll('main textarea,main [contenteditable=true]')]
          .filter(el=>el.getClientRects().length && !el.disabled && !el.readOnly && !el.closest('article,[role=dialog],[data-testid^=tweetTextarea]'));
        if (editors.length !== 1) return false;
        const el=editors[0];
        const read=()=>el.matches('textarea') ? el.value : el.innerText;
        if (read().trim()) return false;
        el.focus();
        if (el.matches('textarea')) {
          Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(el,request);
          el.dispatchEvent(new Event('input',{bubbles:true}));
        } else {
          document.execCommand('insertText',false,request);
        }
        await new Promise(r=>setTimeout(r,200));
        return read().trim()===request.trim();
        """#
        web.callAsyncJavaScript(script, arguments: ["request": request], in: nil, in: .defaultClient) { result in
            hint = (try? result.get() as? Bool) == true
                ? "Confira e envie no Grok. Depois selecione o texto da resposta e toque em Usar seleção."
                : "Não encontrei um campo vazio. Você pode copiar o pedido e colá-lo no Grok."
        }
    }

    private func selection() {
        guard onGrok else { hint = "Volte à conversa do Grok."; return }
        web.evaluateJavaScript("window.getSelection()?.toString()", in: nil, in: .defaultClient) { result in
            guard onGrok, let value = try? result.get() as? String,
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                hint = "Selecione a resposta ou copie no Grok e use Colar na tela de revisão."
                return
            }
            use(value)
            dismiss()
        }
    }
}

private struct GrokPage: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView {
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: URL(string: "https://x.com/i/grok")!))
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

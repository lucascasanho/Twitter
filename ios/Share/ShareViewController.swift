import SwiftUI
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        guard let context = extensionContext else { return }
        let host = UIHostingController(rootView: ShareComposer(context: context))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}

private struct ShareComposer: View {
    let context: NSExtensionContext
    @State private var draft = TweetDraft()
    @State private var loading = true
    @State private var saving = false
    @State private var error = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Seu tweet") {
                    if loading { ProgressView("Recebendo conteúdo…") }
                    TextEditor(text: $draft.text).frame(minHeight: 140).disabled(loading)
                    if let mime = draft.mime {
                        Label(mime, systemImage: "paperclip")
                        Button("Remover anexo") { draft.data = nil; draft.mime = nil }
                    }
                    if !error.isEmpty { Text(error).foregroundStyle(.secondary) }
                }
                Section {
                    Button("Copiar para Novo Tweet") {
                        do {
                            let data = try JSONEncoder().encode(draft)
                            UIPasteboard.general.setItems([[UTType.twitterDraft.identifier: data]],
                                options: [.localOnly: true, .expirationDate: Date(timeIntervalSinceNow: 300)])
                            finish()
                        } catch { self.error = "Falha ao preparar o rascunho." }
                    }
                    Button("Salvar rascunho em Arquivos") { saving = true }
                } footer: {
                    Text("Ao copiar, o rascunho substitui a área de transferência local por até cinco minutos. Abra Novo Tweet e toque em Colar para revisar e publicar. Para guardar um arquivo privado, escolha No Meu iPhone.")
                }.disabled(loading || draft.empty || !draft.valid)
            }
            .navigationTitle("Novo Tweet").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { context.cancelRequest(withError: CocoaError(.userCancelled)) }
                }
            }
            .task { await load() }
            .fileExporter(isPresented: $saving, document: draft, contentType: .twitterDraft, defaultFilename: "Novo Tweet") {
                if case .success = $0 { finish() } else { error = "Rascunho não salvo." }
            }
        }
    }

    private func finish() { context.completeRequest(returningItems: nil, completionHandler: nil) }

    private func load() async {
        defer { loading = false }
        let providers = context.inputItems.compactMap { $0 as? NSExtensionItem }.flatMap { $0.attachments ?? [] }
        for provider in providers.prefix(5) {
            if Task.isCancelled { return }
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
               let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
               ["https","http"].contains(url.scheme ?? "") {
                append(url.absoluteString)
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                      let string = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
                append(string)
            } else if let type = provider.registeredContentTypes.first(where: { $0.conforms(to: .movie) || $0.conforms(to: .image) }),
                      let mime = type.preferredMIMEType, draft.data == nil {
                let data: Data? = await withCheckedContinuation { continuation in
                    provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                        guard let url, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                              size <= TweetDraft.maximum else { continuation.resume(returning: nil); return }
                        continuation.resume(returning: try? Data(contentsOf: url))
                    }
                }
                if let data {
                    draft.data = data
                    draft.mime = mime
                    if draft.valid { continue }
                    draft.data = nil
                    draft.mime = nil
                }
                error = "Anexo incompatível ou maior que 8 MB. Adicione pelo X."
            } else { error = "Há itens não importados. Confira o texto e o anexo." }
        }
        if draft.empty && error.isEmpty { error = "Não consegui ler o conteúdo compartilhado." }
    }

    private func append(_ value: String) {
        if !draft.text.isEmpty { draft.text += "\n" }
        draft.text += value
        if draft.text.utf16.count > 50000 { error = "Reduza o texto antes de salvar." }
    }
}

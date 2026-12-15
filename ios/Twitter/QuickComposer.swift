import SwiftUI
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers

struct QuickComposer: View {
    let entry: QuickEntry
    let close: (Bool) -> Void
    @ObservedObject private var route = QuickRoute.shared
    @State private var confirmed = false
    @Environment(\.scenePhase) private var phase
    @State private var draft: TweetDraft
    @State private var previous: (before: String, after: String)?
    @State private var saving = false
    @State private var importing = false
    @State private var confirming = false
    @State private var discard = false
    @State private var picking = false
    @State private var pickingItem: PhotosPickerItem?
    @State private var status = ""
    @State private var started = false
    @State private var processing = false
    @State private var focused = false
    @StateObject private var review = ReviewModel()

    init(entry: QuickEntry, close: @escaping (Bool) -> Void) {
        self.entry = entry
        self.close = close
        _draft = State(initialValue: TweetDraft(text: entry.text))
    }

    var body: some View {
        VStack(spacing: 0) {
            if discard { discardPrompt }
            else { editorActions }
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    Image("TwitterBird").resizable().scaledToFit().frame(width: 32, height: 32)
                    DraftEditor(text: $draft.text, focused: $focused)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .layoutPriority(1)
                }
                if draft.data != nil {
                    HStack {
                        Label(draft.mime ?? "Anexo", systemImage: "paperclip")
                        Spacer()
                        Button("Remover") { draft.data = nil; draft.mime = nil }
                    }
                }
                if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(.secondary) }
                HStack {
                    Button { picking = true } label: { Image(systemName: "photo.on.rectangle") }
                        .accessibilityLabel("Adicionar mídia").disabled(processing || draft.data != nil)
                    Button { startReview() } label: { Label("Grok", systemImage: "pencil") }
                        .disabled(draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if let previous, draft.text == previous.after {
                        Button("Desfazer") { draft.text = previous.before; self.previous = nil }
                    }
                    Spacer()
                    Text("\(draft.text.count)").monospacedDigit().foregroundStyle(.secondary)
                    if focused {
                        Button { focused = false } label: { Image(systemName: "keyboard.chevron.compact.down") }
                            .accessibilityLabel("Ocultar teclado e mostrar rascunhos")
                    }
                }.buttonStyle(.bordered)
                if !focused && !discard {
                    Divider()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            Button("Salvar rascunho") { saving = true }.disabled(draft.empty || !draft.valid || processing)
                            Button("Abrir") { importing = true }.disabled(!draft.empty || processing)
                            PasteButton(payloadType: TweetDraft.self) { values in
                                if draft.empty, let item = values.first, item.valid { draft = item }
                            }.disabled(!draft.empty || processing)
                        }.buttonStyle(.bordered)
                    }
                    Text("O X valida o limite e confirma o envio. Para arquivos maiores que 8 MB ou câmera, use a mídia no site. Salve rascunhos privados em No Meu iPhone.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .disabled(discard)
            .accessibilityHidden(discard)
            .sheet(isPresented: $review.presented, onDismiss: { review.clear(); focused = true }) { TweetReview(model: review) }
            .alert("Rascunho mantido", isPresented: $route.occupied) {
                Button("OK", role: .cancel) {}
            } message: { Text("Conclua ou salve este texto antes de abrir outro.") }
            .fullScreenCover(isPresented: $confirming, onDismiss: {
                if confirmed && entry.origin == .widget { close(true) }
                else if !confirmed { focused = true }
            }) {
                OfficialComposer(draft: draft) { sent in
                    confirmed = sent
                    confirming = false
                    if sent { draft = TweetDraft(); previous = nil; status = "Tweet enviado." }
                    else { status = "Antes de tentar novamente, verifique se o tweet foi publicado." }
                }
            }
            .fileExporter(isPresented: $saving, document: draft, contentType: .twitterDraft, defaultFilename: "Novo Tweet") {
                if case .success = $0 { status = "Rascunho salvo em Arquivos." }
                else { status = "Não foi possível salvar. O texto foi mantido." }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.twitterDraft]) { result in
                guard let url = try? result.get() else { return }
                processing = true
                Task {
                    defer { processing = false }
                    let item = await Task.detached { () -> TweetDraft? in
                        let access = url.startAccessingSecurityScopedResource()
                        defer { if access { url.stopAccessingSecurityScopedResource() } }
                        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                              size <= 12 * 1024 * 1024 else { return nil }
                        return try? TweetDraft.read(Data(contentsOf: url))
                    }.value
                    if draft.empty, let item { draft = item } else { status = "Não foi possível abrir sem substituir o rascunho." }
                }
            }
            .photosPicker(isPresented: $picking, selection: $pickingItem, matching: .any(of: [.images, .videos]))
            .task(id: pickingItem) {
                guard let item = pickingItem else { return }
                processing = true
                defer { processing = false }
                do {
                    let attachment = try await item.loadTransferable(type: BoundedMedia.self)
                    guard !Task.isCancelled, let attachment else { throw CocoaError(.fileReadUnknown) }
                    let old = draft
                    draft.data = attachment.data
                    draft.mime = attachment.mime
                    if !draft.valid { draft = old; throw CocoaError(.fileReadCorruptFile) }
                    status = ""
                } catch { status = "Mídia incompatível ou maior que 8 MB. Adicione pelo X ao continuar." }
                pickingItem = nil
            }
            .onChange(of: phase) { state in
                if state == .active && !confirming && !review.presented && !saving && !importing && !picking && !discard {
                    focused = true
                }
            }
            .task {
                guard !started else { return }
                started = true
                switch entry.action {
                case .resume where draft.empty: importing = true
                case .media: picking = true
                case .save where !draft.empty && draft.valid: saving = true
                case .review, .shorten:
                    if !draft.text.isEmpty { startReview() } else { focused = true }
                default: focused = true
                }
            }
        }
        .privacySensitive()
        .overlay {
            if phase == .background {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .interactiveDismissDisabled()
    }

    private var editorActions: some View {
        HStack(spacing: 8) {
            Button {
                #if targetEnvironment(simulator) && ROUTING_TESTS
                RoutingProbe.cancelled = true
                #endif
                if draft.empty { close(false) }
                else { focused = false; discard = true }
            } label: {
                Text("Cancelar").frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityIdentifier("QuickTweetCancel")
            .disabled(processing)
            Spacer(minLength: 0)
            Text("Novo Tweet").font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button("Continuar") { confirmed = false; focused = false; confirming = true }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                .accessibilityIdentifier("QuickTweetContinue")
                .disabled(processing || !draft.valid)
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var discardPrompt: some View {
        VStack(spacing: 12) {
            Text("Descartar rascunho?").font(.headline)
            HStack(spacing: 16) {
                Button("Manter") { discard = false; focused = true }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("QuickTweetKeep")
                Button("Descartar", role: .destructive) { close(false) }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("QuickTweetDiscard")
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.bar)
        .accessibilityElement(children: .contain)
    }

    private func startReview() {
        focused = false
        review.beginNative(draft.text) { old, suggestion in
            guard old == draft.text else { return false }
            draft.text = suggestion
            previous = (old, suggestion)
            return true
        }
    }
}

private struct BoundedMedia: Transferable {
    let data: Data
    let mime: String
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { try load($0.file) }
        FileRepresentation(importedContentType: .movie) { try load($0.file) }
    }
    static func load(_ url: URL) throws -> BoundedMedia {
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        guard let size = info.fileSize, size <= TweetDraft.maximum,
              let mime = info.contentType?.preferredMIMEType else { throw CocoaError(.fileReadTooLarge) }
        return BoundedMedia(data: try Data(contentsOf: url), mime: mime)
    }
}

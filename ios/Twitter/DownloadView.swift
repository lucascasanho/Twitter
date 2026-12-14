import Photos
import SwiftUI

@MainActor
final class DownloadModel: ObservableObject {
    @Published var presented = false
    @Published private(set) var clips = [MediaClip]()
    @Published private(set) var progress: Double?
    @Published private(set) var result: URL?
    @Published private(set) var message = ""
    @Published private(set) var saving = false
    private var task: Task<Void, Never>?
    private var folder: URL?

    func offer(_ clips: [MediaClip]) {
        guard !presented else { return }
        self.clips = clips
        if clips.isEmpty {
            message = "O player ainda não forneceu um arquivo compatível. Dê play, aguarde alguns segundos e toque na seta novamente. Se necessário, abra o tweet e atualize a página. Lives e mídia protegida não são compatíveis."
        }
        presented = true
    }

    func start(_ clip: MediaClip) {
        guard task == nil, result == nil else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        folder = dir
        progress = 0
        message = clip.gif ? "Preparando GIF animado…" : "Baixando vídeo…"
        task = Task {
            do {
                let url = try await MediaTransfer.run(clip, in: dir) { [weak self] value in
                    Task { @MainActor in
                        guard let self, self.folder == dir, let old = self.progress else { return }
                        if abs(old - value) >= 0.005 { self.progress = value }
                    }
                }
                try Task.checkCancellation()
                result = url
                message = "Download concluído"
            } catch {
                try? FileManager.default.removeItem(at: dir)
                guard folder == dir else { return }
                message = Task.isCancelled ? "Download cancelado" : error.localizedDescription
            }
            progress = nil
            task = nil
        }
    }

    func cancel() { task?.cancel() }

    func clear() {
        cancel()
        if let folder, task == nil {
            Task.detached { try? FileManager.default.removeItem(at: folder) }
        }
        folder = nil
        task = nil
        result = nil
        progress = nil
        message = ""
        clips = []
    }

    func save() {
        guard let url = result, !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else { throw MediaError.photos }
                try await PHPhotoLibrary.shared().performChanges {
                    let request = PHAssetCreationRequest.forAsset()
                    request.addResource(with: url.pathExtension == "gif" ? .photo : .video, fileURL: url, options: nil)
                }
                message = "Salvo no Fotos"
            } catch { message = error.localizedDescription }
        }
    }
}

struct DownloadView: View {
    @ObservedObject var model: DownloadModel
    @State private var export = false
    @State private var share = false

    var body: some View {
        NavigationStack {
            List {
                if !model.message.isEmpty { Text(model.message).accessibilityAddTraits(.updatesFrequently) }
                if let progress = model.progress {
                    if progress > 0 {
                        ProgressView(value: progress) { Text(progress, format: .percent.precision(.fractionLength(0))) }
                    } else { ProgressView() }
                    Button("Cancelar", role: .cancel) { model.cancel() }
                } else if model.result != nil {
                    Group {
                        Button { model.save() } label: { Label("Salvar no Fotos", systemImage: "photo") }
                        Button { export = true } label: { Label("Salvar em Arquivos", systemImage: "folder") }
                        Button { share = true } label: { Label("Compartilhar", systemImage: "square.and.arrow.up") }
                    }
                    .disabled(model.saving)
                } else if !model.clips.isEmpty {
                    ForEach(model.clips.indices, id: \.self) { index in
                        let clip = model.clips[index]
                        Button { model.start(clip) } label: {
                            Label((clip.gif ? "Baixar GIF" : "Baixar vídeo") +
                                (model.clips.count > 1 ? " \(index + 1)" : ""), systemImage: "arrow.down.circle")
                        }
                    }
                    if model.clips.count == 1, let clip = model.clips.first, let video = clip.videoAlternative {
                        Button { model.start(video) } label: { Label("Baixar animação em MP4", systemImage: "film") }
                    }
                    Text("A melhor versão compatível será baixada do servidor de mídia do Twitter.").font(.footnote)
                }
            }
            .sheet(isPresented: $export) { if let url = model.result { FileExport(url: url) } }
            .sheet(isPresented: $share) { if let url = model.result { ShareMedia(url: url) } }
            .navigationTitle("Mídia do tweet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fechar") { model.presented = false }.disabled(model.saving)
                }
            }
        }
        .interactiveDismissDisabled(model.saving)
        .presentationDetents([.medium, .large])
    }
}

private struct FileExport: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        UIDocumentPickerViewController(forExporting: [url], asCopy: true)
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
}

private struct ShareMedia: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

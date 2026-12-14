import Photos
import SwiftUI

struct MediaJob: Identifiable {
    let id = UUID()
    let clip: MediaClip
    var step: TransferStep = .preparing
    var progress: Double?
    var file: URL?
    var detail = ""
    var active: Bool { [.preparing,.downloading,.converting,.processing,.saving].contains(step) }
}

@MainActor
final class DownloadModel: ObservableObject {
    @Published var presented = false
    @Published private(set) var clips: [MediaClip] = []
    @Published private(set) var jobs: [MediaJob] = []
    @Published var message = ""
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ClassicMedia", isDirectory: true)
    private var allowance = UIBackgroundTaskIdentifier.invalid

    init() {
        // No signed media links or session state are persisted.
        try? FileManager.default.removeItem(at: folder)
    }

    func offer(_ clips: [MediaClip]) {
        guard !presented else { return }
        self.clips = clips
        message = clips.isEmpty ? "O site ainda não forneceu uma variante exportável. Reabra o tweet e tente novamente. Lives e conteúdo protegido não são compatíveis." : ""
        presented = true
    }

    func closeOffer() { clips = []; message = "" }

    func queue(_ inputs: [MediaClip]) {
        message = ""
        for clip in inputs {
            if let existing = jobs.first(where: { $0.clip.gif == clip.gif && $0.clip.sources == clip.sources && ($0.active || $0.file != nil) }) {
                message = existing.active ? "Essa mídia já está na fila." : "Essa mídia já está disponível abaixo."
                continue
            }
            guard jobs.count < 12 else { message = "Remova um item da lista para adicionar outra mídia."; break }
            jobs.append(MediaJob(clip: clip))
        }
        pump()
    }

    private func change(_ id: UUID, _ edit: (inout MediaJob) -> Void) {
        if let i = jobs.firstIndex(where: { $0.id == id }) { edit(&jobs[i]) }
    }

    private func pump() {
        for job in jobs where tasks.count < 2 && job.step == .preparing && tasks[job.id] == nil {
            if allowance == .invalid {
                allowance = UIApplication.shared.beginBackgroundTask(withName: "Finalizar mídia") { [weak self] in
                    Task { @MainActor in self?.expire() }
                }
            }
            let id = job.id
            let dir = folder.appendingPathComponent(id.uuidString, isDirectory: true)
            tasks[id] = Task {
                defer {
                    tasks[id] = nil
                    pump()
                }
                do {
                    let file = try await MediaTransfer.run(job.clip, in: dir, phase: { [weak self] step in
                        Task { @MainActor in
                            guard let self, self.tasks[id] != nil else { return }
                            self.change(id) { $0.step = step; $0.progress = nil }
                        }
                    }) { [weak self] value in
                        Task { @MainActor in
                            guard let self, self.tasks[id] != nil,
                                  let item = self.jobs.first(where: { $0.id == id }),
                                  abs((item.progress ?? 0) - value) >= 0.01 || value == 1 else { return }
                            self.change(id) { $0.progress = value }
                        }
                    }
                    try Task.checkCancellation()
                    change(id) { $0.file = file; $0.step = .ready; $0.progress = nil }
                } catch {
                    try? FileManager.default.removeItem(at: dir)
                    change(id) {
                        $0.step = Task.isCancelled ? .cancelled : .failed
                        $0.detail = Task.isCancelled ? "Transferência interrompida." : Self.explain(error)
                        $0.progress = nil
                    }
                }
            }
        }
        if tasks.isEmpty { endAllowance() }
    }

    private static func explain(_ error: Error) -> String {
        if let error = error as? MediaError { return error.localizedDescription }
        if let error = error as? URLError, error.code != .cancelled { return "Falha de conexão com o servidor de mídia. Tente novamente." }
        if (error as NSError).code == NSFileWriteOutOfSpaceError { return "Não há espaço livre suficiente." }
        return "Não foi possível processar ou salvar a mídia. Confira o espaço disponível e tente outra variante."
    }

    private func expire() {
        for job in jobs where job.active && job.step != .saving { cancel(job.id) }
        endAllowance()
    }

    private func endAllowance() {
        guard allowance != .invalid else { return }
        UIApplication.shared.endBackgroundTask(allowance)
        allowance = .invalid
    }

    func cancel(_ id: UUID) {
        if let task = tasks[id] { task.cancel() }
        else { change(id) { $0.step = .cancelled } }
    }

    func retry(_ job: MediaJob) {
        guard !job.active, job.file == nil else { return }
        remove(job)
        queue([job.clip])
    }

    func remove(_ job: MediaJob) {
        guard !job.active else { return }
        jobs.removeAll { $0.id == job.id }
        if let url = job.file {
            Task.detached { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        }
    }

    func saving(_ id: UUID) { change(id) { $0.step = .saving; $0.detail = "" } }
    func finish(_ id: UUID, _ step: TransferStep, _ text: String) {
        change(id) { $0.step = step; $0.detail = text }
    }

    func photos(_ job: MediaJob) {
        guard let url = job.file, !job.active else { return }
        saving(job.id)
        Task {
            do {
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else { throw MediaError.photos }
                try await PHPhotoLibrary.shared().performChanges {
                    let request = PHAssetCreationRequest.forAsset()
                    request.addResource(with: url.pathExtension == "gif" ? .photo : .video, fileURL: url, options: nil)
                }
                finish(job.id, .saved, "Salvo no Fotos")
            } catch { finish(job.id, .failed, Self.explain(error)) }
        }
    }
}

private struct Delivery: Identifiable {
    let id: UUID
    let file: URL
    let sharing: Bool
}

struct DownloadView: View {
    @ObservedObject var model: DownloadModel
    @State private var delivery: Delivery?
    @AppStorage("mediaDestination") private var destination = 0
    @AppStorage("mediaQuality") private var quality = 0
    private let destinations = ["Salvar no Fotos", "Salvar em Arquivos", "Compartilhar"]

    private func deliver(_ job: MediaJob, to target: Int) {
        guard let file = job.file else { return }
        if target == 0 { model.photos(job); return }
        model.saving(job.id)
        delivery = Delivery(id: job.id, file: file, sharing: target == 2)
    }

    private func row(_ job: MediaJob, index: Int) -> some View {
        Section((job.clip.gif ? "GIF " : "Vídeo ") + String(index + 1)) {
            Text(job.step.rawValue).accessibilityAddTraits(.updatesFrequently)
            if !job.detail.isEmpty { Text(job.detail).font(.footnote) }
            if job.active {
                if let value = job.progress {
                    ProgressView(value: value) { Text(value, format: .percent.precision(.fractionLength(0))) }
                } else { ProgressView() }
                if job.step != .saving { Button("Cancelar") { model.cancel(job.id) } }
            } else {
                if job.file != nil {
                    Button(destinations.indices.contains(destination) ? destinations[destination] : destinations[0]) {
                        deliver(job, to: destination)
                    }
                    Menu("Outros destinos") {
                        ForEach(destinations.indices, id: \.self) { i in
                            Button(destinations[i]) { deliver(job, to: i) }
                        }
                    }
                } else { Button("Tentar novamente") { model.retry(job) } }
                Button("Remover da lista", role: .destructive) { model.remove(job) }
            }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if !model.message.isEmpty { Text(model.message) }
                if !model.clips.isEmpty {
                    Section("Mídia do tweet") {
                        let sizes = Set(model.clips.filter { !$0.gif }.flatMap(\.sizes)).sorted(by: >)
                        if !sizes.isEmpty {
                            Picker("Qualidade padrão", selection: Binding(get: { sizes.contains(quality) ? quality : 0 },
                                                                          set: { quality = $0 })) {
                                Text("Melhor disponível").tag(0)
                                ForEach(sizes, id: \.self) { Text("\($0)p").tag($0) }
                            }
                        }
                        ForEach(model.clips.indices, id: \.self) { i in
                            let clip = model.clips[i]
                            let chosen = clip.choosing(quality)
                            Button((clip.gif ? "Baixar GIF" : "Baixar vídeo") + (model.clips.count > 1 ? " \(i + 1)" : "")) {
                                model.queue([chosen])
                            }
                            if let alternative = clip.videoAlternative {
                                Button("Baixar animação em MP4") { model.queue([alternative]) }
                            } else if !clip.gif && !clip.sizes.contains(quality) {
                                Text("Melhor variante compatível").font(.caption)
                            }
                        }
                        if model.clips.count > 1 {
                            Button("Baixar todos") { model.queue(model.clips.map { $0.choosing(quality) }) }
                        }
                    }
                }
                Picker("Destino padrão", selection: $destination) {
                    ForEach(destinations.indices, id: \.self) { i in Text(destinations[i]).tag(i) }
                }
                Text("Continue navegando e volte por Configurações → Downloads. Salve os arquivos antes de encerrar o app.").font(.footnote)
                ForEach(Array(model.jobs.enumerated()), id: \.element.id) { index, job in row(job, index: index) }
            }
            .sheet(item: $delivery) { request in
                MediaDelivery(request: request) { step, text in
                    model.finish(request.id, step, text)
                    delivery = nil
                }.interactiveDismissDisabled()
            }
            .navigationTitle("Downloads")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fechar") { model.presented = false } }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct MediaDelivery: UIViewControllerRepresentable {
    let request: Delivery
    let finish: (TransferStep, String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIViewController {
        if request.sharing {
            let sheet = UIActivityViewController(activityItems: [request.file], applicationActivities: nil)
            sheet.completionWithItemsHandler = { _, done, _, error in
                DispatchQueue.main.async {
                    if error != nil { finish(.failed, "Falha ao compartilhar.") }
                    else { finish(.ready, done ? "Ação de compartilhamento concluída." : "Compartilhamento cancelado.") }
                }
            }
            return sheet
        }
        let picker = UIDocumentPickerViewController(forExporting: [request.file], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: MediaDelivery
        init(parent: MediaDelivery) { self.parent = parent }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            parent.finish(.ready, "Exportação cancelada.")
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let target = urls.first else { parent.finish(.ready, "Destino não confirmado."); return }
            let source = parent.request.file
            Task { @MainActor in
                let result = await Task.detached(priority: .utility) {
                    let scoped = target.startAccessingSecurityScopedResource()
                    defer { if scoped { target.stopAccessingSecurityScopedResource() } }
                    return MediaTransfer.sameFile(source, target)
                }.value
                switch result {
                case true: parent.finish(.saved, "Cópia verificada em Arquivos")
                case false: parent.finish(.failed, "O arquivo exportado difere do original.")
                case nil: parent.finish(.ready, "O provedor não permitiu verificar a cópia. Confira em Arquivos.")
                }
            }
        }
    }
}

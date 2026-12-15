import SwiftUI
import WebKit

struct ContentView: View {
    @ObservedObject var notifications: NotificationService
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("filterPromoted") private var filterPromoted = true
    @AppStorage("filterRecommendations") private var filterRecommendations = true
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hidePremium") private var hidePremium = true
    @AppStorage("classicTerms") private var classicTerms = true
    @State private var activationID = UUID()
    @State private var diagnosticID = UUID()
    @State private var diagnosticText = "Toque para verificar o filtro na página atual."
    @State private var wasBackgrounded = false
    @AppStorage("preferFollowing") private var preferFollowing = true
    @State private var refreshID = UUID()
    @StateObject private var downloads = DownloadModel()
    @StateObject private var reading = ReadingStore()
    @StateObject private var review = ReviewModel()
    @AppStorage("offeredNotificationsV2") private var offeredNotifications = false
    @State private var offeringNotifications = false
    @State private var showingSettings = false
    @State private var reopenDownloads = false
    @State private var isLoading = false
    @State private var loadError: String?

    var body: some View {
        ZStack(alignment: .top) {
            TwitterWebView(
                notifications: notifications,
                reading: reading,
                observeUnread: notifications.preferences.enabled,
                destination: notifications.destination,
                downloads: downloads,
                review: review,
                showingSettings: $showingSettings,
                hidePromoted: filterPromoted,
                hideRecommendations: filterRecommendations,
                preferFollowing: preferFollowing,
                hidePremium: hidePremium,
                classicTerms: classicTerms,
                activationID: activationID,
                diagnosticID: diagnosticID,
                diagnosticText: $diagnosticText,
                isLoading: $isLoading,
                loadError: $loadError
            )
            .id(refreshID)
            .ignoresSafeArea(.keyboard, edges: .bottom)

            if !reading.preview.isEmpty && loadError == nil {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Leitura salva · Atualizando", systemImage: "clock")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(reading.preview) { row in
                        Text(verbatim: row.author).font(.headline).lineLimit(1)
                        Text(verbatim: row.text).lineLimit(3)
                        Divider()
                    }
                }
                .padding().background(Color(uiColor: .systemBackground)).padding(.top, 96)
                .allowsHitTesting(false)
            } else if isLoading {
                ProgressView("Carregando…")
                    .padding(12)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
            }

            if let loadError {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.largeTitle)
                    Text("Não foi possível carregar o Twitter")
                        .font(.headline)
                    Text(loadError)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Tentar novamente") { refreshID = UUID() }
                        .buttonStyle(.borderedProminent)
                    if let owner = reading.available {
                        Button("Ler tweets salvos de @" + owner) { reading.openLast() }
                    }
                }
                .padding(20)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding()
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if notifications.total > 0 && !isLoading && loadError == nil && !review.presented {
                Button {
                    notifications.openUnread()
                } label: {
                    Label(notifications.total == 1 ? "1 aviso não lido" : "\(notifications.total) avisos não lidos", systemImage: "bell.fill")
                        .font(.subheadline.bold()).monospacedDigit()
                        .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.blue.opacity(0.10)).foregroundStyle(Color.accentColor)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if review.ready && !isLoading && loadError == nil {
                HStack {
                Button { review.capture() } label: {
                    Label("Revisar com Grok", systemImage: "pencil")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .accessibilityHint("Abre a revisão sem enviar o texto")
                if review.canUndo {
                    Button("Desfazer") { review.undo() }
                }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(.bar)
            }
        }
        .task {
            await notifications.updatePermission()
            if !offeredNotifications && !notifications.preferences.enabled && notifications.canAsk {
                offeringNotifications = true
            }
        }
        .alert("Receber notificações?", isPresented: $offeringNotifications) {
            Button("Ativar com verificação em segundo plano") {
                offeredNotifications = true
                Task {
                    await notifications.enable()
                    if notifications.preferences.enabled { notifications.preferences.background = true }
                }
            }
            Button("Ativar apenas durante o uso") {
                offeredNotifications = true
                Task { await notifications.enable() }
            }
            Button("Agora não", role: .cancel) { offeredNotifications = true }
        } message: {
            Text("Receba avisos na Tela Bloqueada, na Central de Notificações e no ícone. Em segundo plano, o app usa dados para verificar o site quando o iOS permitir.")
        }
        .sheet(isPresented: $review.presented, onDismiss: review.clear) {
            TweetReview(model: review)
        }
        .confirmationDialog("Grok", isPresented: $review.menu) {
            Button("Gerar imagem") { review.image() }
            Button("Melhore seu tweet com o Grok") { review.capture() }.disabled(!review.ready)
            Button("Cancelar", role: .cancel) {}
        }
        .alert("Compositor", isPresented: $review.showNotice) {
            Button("OK", role: .cancel) {}
        } message: { Text(review.notice) }
        .sheet(isPresented: $downloads.presented, onDismiss: downloads.closeOffer) {
            DownloadView(model: downloads)
        }
        .sheet(item: $reading.selection) { selection in
            CachedReadingView(selection: selection)
        }
        .onChange(of: notifications.destination) { destination in
            if destination != nil { showingSettings = false }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background {
                reading.view?.evaluateJavaScript("window.classicReading?.save()", in: nil, in: .defaultClient, completionHandler: nil)
                wasBackgrounded = true
                notifications.scheduleRefresh()
            }
            if phase == .active { notifications.foreground() }
            if phase == .active && wasBackgrounded {
                wasBackgrounded = false
                activationID = UUID()
            }
        }
        .sheet(isPresented: $showingSettings, onDismiss: {
            if reopenDownloads { reopenDownloads = false; downloads.presented = true }
        }) {
            NavigationStack {
                Form {
                    Section {
                        Button {
                            showingSettings = false
                            QuickRoute.shared.open(.write)
                        } label: { Label("Novo Tweet", systemImage: "square.and.pencil") }
                        NavigationLink {
                            NotificationSettings(service: notifications)
                        } label: {
                            Label("Notificações", systemImage: "bell.badge")
                        }
                        Button {
                            reopenDownloads = true
                            showingSettings = false
                        } label: { Label("Downloads (\(downloads.jobs.count))", systemImage: "arrow.down.circle") }
                    }

                    Section("Aparência") {
                        Picker("Tema", selection: $appearance) {
                            Text("Seguir o iPhone").tag("system")
                            Text("Claro").tag("light")
                            Text("Escuro").tag("dark")
                        }
                        .pickerStyle(.inline)
                    }

                    Section("Feed") {
                        Toggle("Priorizar Seguindo → Recente", isOn: $preferFollowing)
                        Text("Selecione Seguindo e Recente no site. O Twitter preserva sua leitura e busca novidades quando reconhece essa ordem.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Toggle("Ocultar tweets promovidos", isOn: $filterPromoted)
                        Text("Atualize o feed ao mudar o filtro. Alguns formatos podem escapar.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Toggle("Ocultar ofertas do Premium", isOn: $hidePremium)
                        Text("Oculta atalhos e módulos de assinatura reconhecidos. Não libera recursos pagos.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Toggle("Termos clássicos (Tweet e Retweet)", isOn: $classicTerms)

                        Toggle("Ocultar recomendações", isOn: $filterRecommendations)
                        Text("Oculta sugestões de contas e recomendações identificadas nos lotes recentes.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Section("Leitura local") {
                        if let owner = reading.available {
                            Button("Ler tweets salvos de @" + owner) {
                                showingSettings = false
                                reading.openLast()
                            }
                            Button("Limpar leitura de todas as contas", role: .destructive) { reading.clear() }
                        }
                        Text("Guarda no iPhone a posição e o texto de até 300 tweets por conta, nas três últimas contas. Sair da sessão reconhecida limpa as cópias.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }

                    Section("Diagnóstico de anúncios") {
                        Button("Verificar filtro agora") { diagnosticID = UUID() }
                        Text(diagnosticText)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                        Text("Apenas contagens da página atual; nenhum texto de tweet, nome, link ou credencial é coletado.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Section("Sobre") {
                        LabeledContent(
                            "Versão",
                            value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Desconhecida"
                        )
                        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
                        let revision = Bundle.main.object(forInfoDictionaryKey: "TwitterSourceRevision") as? String ?? ""
                        LabeledContent("Build", value: build + (revision.count == 40 ? " · " + String(revision.prefix(12)) : " · local"))
                        if let creditsURL = URL(string: "https://github.com/lucascasanho/Twitter/blob/development/THIRD_PARTY_NOTICES.md") {
                            Link("Créditos e licenças", destination: creditsURL)
                        }
                        Text("Cliente independente baseado no site do Twitter via WebKit; não é afiliado nem endossado pela plataforma.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Section {
                        Text("A sessão é mantida pelo armazenamento padrão do WebKit. O aplicativo não solicita nem exporta senha, cookies ou tokens.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Configurações")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Concluir") { showingSettings = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

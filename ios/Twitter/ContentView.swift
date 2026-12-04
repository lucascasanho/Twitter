import SwiftUI

struct ContentView: View {
        @AppStorage("appearance") private var appearance = "system"
        @AppStorage("filterPromoted") private var filterPromoted = true
        @AppStorage("filterRecommendations") private var filterRecommendations = true
        @AppStorage("preferFollowing") private var preferFollowing = true
        @State private var refreshID = UUID()
        @State private var showingSettings = false
        @State private var isLoading = false
        @State private var loadError: String?

        var body: some View {
                    NavigationStack {
                                    ZStack(alignment: .top) {
                                                        TwitterWebView(
                                                                                hidePromoted: filterPromoted,
                                                                                hideRecommendations: filterRecommendations,
                                                                                preferFollowing: preferFollowing,
                                                                                isLoading: $isLoading,
                                                                                loadError: $loadError
                                                        )
                                                        .id(refreshID)
                                                        .ignoresSafeArea(edges: .bottom)

                                                        if isLoading {
                                                                                ProgressView("Carregando…")
                                                                                    .padding(12)
                                                                                    .background(.regularMaterial, in: Capsule())
                                                                                    .padding(.top, 8)
                                                        }

                                                        if let loadError {
                                                                                VStack(spacing: 12) {
                                                                                                            Image(systemName: "wifi.exclamationmark")
                                                                                                                .font(.largeTitle)
                                                                                                            Text("Não foi possível carregar o X")
                                                                                                                .font(.headline)
                                                                                                            Text(loadError)
                                                                                                                .font(.footnote)
                                                                                                                .foregroundStyle(.secondary)
                                                                                                                .multilineTextAlignment(.center)
                                                                                                            Button("Tentar novamente") { refreshID = UUID() }
                                                                                                                .buttonStyle(.borderedProminent)
                                                                                }
                                                                                .padding(20)
                                                                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                                                                                .padding()
                                                        }
                                    }
                                    .navigationTitle("")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar {
                                                        ToolbarItem(placement: .principal) {
                                                                                HStack(spacing: 7) {
                                                                                                            Image("TwitterBird")
                                                                                                                .resizable()
                                                                                                                .scaledToFit()
                                                                                                                .frame(width: 22, height: 18)
                                                                                                            Text("Twitter")
                                                                                                                .font(.headline.weight(.semibold))
                                                                                }
                                                                                .accessibilityElement(children: .combine)
                                                        }
                                                        ToolbarItem(placement: .navigationBarLeading) {
                                                                                Button { showingSettings = true } label: {
                                                                                                            Image(systemName: "gearshape")
                                                                                }
                                                                                .accessibilityLabel("Configurações")
                                                        }
                                                        ToolbarItem(placement: .navigationBarTrailing) {
                                                                                Button { refreshID = UUID() } label: {
                                                                                                            Image(systemName: "arrow.clockwise")
                                                                                }
                                                                                .accessibilityLabel("Atualizar feed")
                                                        }
                                    }
                    }
                    .sheet(isPresented: $showingSettings) {
                                    NavigationStack {
                                                        Form {
                                                                                Section("Aparência") {
                                                                                                            Picker("Tema", selection: $appearance) {
                                                                                                                                            Text("Seguir o iPhone").tag("system")
                                                                                                                                            Text("Claro").tag("light")
                                                                                                                                            Text("Escuro").tag("dark")
                                                                                                            }
                                                                                                            .pickerStyle(.inline)
                                                                                }

                                                                                Section("Feed") {
                                                                                                            Toggle("Priorizar Seguindo", isOn: $preferFollowing)
                                                                                                            Text("Tenta abrir Seguindo e ocultar a aba Para Você. A navegação do site pode mudar.")
                                                                                                                .font(.footnote)
                                                                                                                .foregroundStyle(.secondary)

                                                                                                            Toggle("Ocultar publicações promovidas", isOn: $filterPromoted)
                                                                                                            Text("Filtro local experimental; pode não identificar todos os formatos de publicidade.")
                                                                                                                .font(.footnote)
                                                                                                                .foregroundStyle(.secondary)

                                                                                                            Toggle("Ocultar recomendações", isOn: $filterRecommendations)
                                                                                                            Text("Oculta apenas módulos identificados como sugestões de contas; não remove publicações comuns.")
                                                                                                                .font(.footnote)
                                                                                                                .foregroundStyle(.secondary)
                                                                                }

                                                                                Section("Sobre") {
                                                                                                            LabeledContent(
                                                                                                                                            "Versão",
                                                                                                                                            value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Desconhecida"
                                                                                                            )
                                                                                                            if let creditsURL = URL(string: "https://github.com/lucascasanho/Twitter/blob/development/THIRD_PARTY_NOTICES.md") {
                                                                                                                                            Link("Créditos e licenças", destination: creditsURL)
                                                                                                            }
                                                                                                            Text("Cliente independente baseado no site do X via WebKit; não é afiliado nem endossado pela plataforma.")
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

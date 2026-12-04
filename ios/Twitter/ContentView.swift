import SwiftUI

struct ContentView: View {
    @AppStorage("appearance") private var appearance = "system"
    @State private var refreshID = UUID()
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            TwitterWebView()
                .id(refreshID)
                .ignoresSafeArea(edges: .bottom)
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
                        Label("Seguindo como feed inicial", systemImage: "person.2")
                        Label("Posts promovidos ocultos", systemImage: "nosign")
                        Label("Sem recomendações patrocinadas", systemImage: "hand.raised")
                    }
                    Section {
                        Text("A sessão é mantida pelo armazenamento do Safari/WebKit no iOS. O aplicativo não solicita nem exporta sua senha ou cookies.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Twitter")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Concluir") { showingSettings = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

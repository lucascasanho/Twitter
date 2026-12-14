import SwiftUI
import AVFAudio

@main
struct TwitterApp: App {
    @UIApplicationDelegateAdaptor(NotificationService.self) private var notifications
    @AppStorage("appearance") private var appearance = "system"

    init() {
        // Ambient mixes with Music and podcasts and respects the silent switch.
        // Let the system activate the session only when playback actually starts.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
    }

    private var preferredScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            LaunchView(notifications: notifications)
                .preferredColorScheme(preferredScheme)
        }
    }
}

private struct LaunchView: View {
    @ObservedObject var notifications: NotificationService
    @ObservedObject private var route = QuickRoute.shared
    @State private var initialized = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            if initialized {
                ContentView(notifications: notifications)
            } else {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                Image("TwitterBird").resizable().scaledToFit().frame(width: 64)
            }
            if let entry = route.entry {
                QuickComposer(entry: entry) {
                    route.entry = nil
                    initialized = true
                }
                .id(entry.id)
                .privacySensitive()
                .overlay {
                    if phase == .background { Color(uiColor: .systemBackground).ignoresSafeArea() }
                }
            }
        }
        .onOpenURL { route.link($0) }
        .task {
            // Allow SwiftUI to deliver a cold-launch scene URL before starting the home page.
            try? await Task.sleep(nanoseconds: 140_000_000)
            if route.entry == nil && !Task.isCancelled { initialized = true }
        }
        .alert("Já existe um rascunho aberto", isPresented: $route.occupied) {
            Button("OK", role: .cancel) {}
        } message: { Text("O texto existente foi mantido. Salve ou feche antes de abrir outro.") }
    }
}

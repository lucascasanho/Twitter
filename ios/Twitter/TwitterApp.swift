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
            ContentView(notifications: notifications)
                .preferredColorScheme(preferredScheme)
        }
    }
}

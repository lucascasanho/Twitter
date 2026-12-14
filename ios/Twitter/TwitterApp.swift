import SwiftUI

@main
struct TwitterApp: App {
    @UIApplicationDelegateAdaptor(NotificationService.self) private var notifications
    @AppStorage("appearance") private var appearance = "system"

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

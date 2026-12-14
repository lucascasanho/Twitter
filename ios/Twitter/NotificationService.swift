import BackgroundTasks
import SwiftUI
import UserNotifications

@MainActor
final class NotificationService: NSObject, UIApplicationDelegate, ObservableObject, UNUserNotificationCenterDelegate {
    private static let preferencesKey = "notifications.preferences"
    private static let countsKey = "notifications.counts"
    private let center = UNUserNotificationCenter.current()
    private var delivery: Task<Void, Never>?
    private var refresh: UnreadRefresh?

    @Published var preferences = NotificationPreferences() {
        didSet {
            guard preferences != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(preferences), forKey: Self.preferencesKey)
            if !preferences.enabled { state = UnreadState() }
            reconcile()
            scheduleRefresh()
        }
    }
    @Published private(set) var state = UnreadState() {
        didSet {
            if state.counts.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.countsKey)
            } else {
                UserDefaults.standard.set(try? JSONEncoder().encode(state), forKey: Self.countsKey)
            }
        }
    }
    @Published private(set) var settings: UNNotificationSettings?
    @Published private(set) var requesting = false
    @Published var destination: Inbox?
    @Published var feedback: String?

    override init() {
        let defaults = UserDefaults.standard
        let options = defaults.data(forKey: Self.preferencesKey).flatMap {
            try? JSONDecoder().decode(NotificationPreferences.self, from: $0)
        } ?? NotificationPreferences()
        _preferences = Published(initialValue: options)
        if options.enabled, let data = defaults.data(forKey: Self.countsKey),
           let saved = try? JSONDecoder().decode(UnreadState.self, from: data) {
            _state = Published(initialValue: saved)
        }
        super.init()
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        center.delegate = self
        BGTaskScheduler.shared.register(forTaskWithIdentifier: UnreadRefresh.identifier, using: .main) { [weak self] task in
            MainActor.assumeIsolated {
                guard let self, let task = task as? BGAppRefreshTask else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.runRefresh(task)
            }
        }
        return true
    }

    func updatePermission() async {
        settings = await center.notificationSettings()
        if (settings?.authorizationStatus == .denied || settings?.authorizationStatus == .notDetermined) && preferences.enabled {
            preferences.enabled = false
        } else if preferences.enabled {
            reconcile()
        }
    }

    func enable() async {
        guard !requesting else { return }
        requesting = true
        defer { requesting = false }
        feedback = nil
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .badge, .sound])
            await updatePermission()
            preferences.enabled = granted
        } catch {
            feedback = "Não foi possível solicitar a autorização. Tente novamente."
        }
    }

    func receive(_ snapshot: UnreadState) {
        guard preferences.enabled else { return }
        let previous = state
        var current = previous
        let increased = current.merge(snapshot, preferences: preferences)
        guard previous != current else { return }
        state = current
        let decreased = Inbox.allCases.filter { (current.counts[$0] ?? 0) < (previous.counts[$0] ?? 0) }
        reconcile(increased, clearing: decreased)
        if current.counts.isEmpty { destination = nil }
        if previous.counts.isEmpty || current.counts.isEmpty { scheduleRefresh() }
    }

    // Serialize badge writes and notification replacements, including a read that
    // arrives while the previous request is still being submitted to iOS.
    private func reconcile(_ increased: [Inbox] = [], clearing: [Inbox] = []) {
        let previous = delivery
        let counts = state.counts
        delivery = Task {
            await previous?.value
            for inbox in Inbox.allCases {
                if clearing.contains(inbox) || !preferences.includes(inbox) ||
                    !preferences.alerts || state.counts[inbox, default: 0] == 0 {
                    center.removeDeliveredNotifications(withIdentifiers: [inbox.identifier])
                    center.removePendingNotificationRequests(withIdentifiers: [inbox.identifier])
                }
            }
            if !preferences.enabled || !preferences.alerts {
                center.removePendingNotificationRequests(withIdentifiers: ["twitter.test"])
                center.removeDeliveredNotifications(withIdentifiers: ["twitter.test"])
            }
            do {
                try await center.setBadgeCount(state.badge(for: preferences))
            } catch {
                if preferences.enabled && preferences.badge {
                    feedback = "Confira a permissão de avisos no ícone nos Ajustes do iPhone."
                }
            }
            for inbox in increased where preferences.alerts && preferences.includes(inbox) {
                guard let count = counts[inbox], state.counts[inbox] == count else { continue }
                let content = UNMutableNotificationContent()
                content.title = inbox.title
                content.body = inbox.summary(count)
                content.threadIdentifier = inbox.identifier
                if preferences.sound { content.sound = .default }
                do {
                    try await center.add(UNNotificationRequest(identifier: inbox.identifier, content: content, trigger: nil))
                } catch {
                    feedback = "O iPhone não conseguiu mostrar o alerta."
                }
            }
        }
    }

    func testAlert() async {
        let content = UNMutableNotificationContent()
        content.title = "Teste do Twitter"
        content.body = "Os alertas locais estão funcionando."
        if preferences.sound { content.sound = .default }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: "twitter.test", content: content, trigger: trigger))
            feedback = "Teste agendado para daqui a 5 segundos."
        } catch {
            feedback = "Não foi possível agendar o teste."
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification,
                                             withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             didReceive response: UNNotificationResponse,
                                             withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let inbox = Inbox.allCases.first(where: { $0.identifier == id }) else {
            completionHandler()
            return
        }
        Task { @MainActor in
            if preferences.includes(inbox) { destination = inbox }
            completionHandler()
        }
    }

    private var canRefresh: Bool {
        preferences.enabled && preferences.background && !state.counts.isEmpty &&
            (preferences.activity || preferences.messages)
    }

    func scheduleRefresh() {
        let scheduler = BGTaskScheduler.shared
        scheduler.cancel(taskRequestWithIdentifier: UnreadRefresh.identifier)
        guard canRefresh else {
            refresh?.finish(false)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: UnreadRefresh.identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        do { try scheduler.submit(request) }
        catch { feedback = "Verifique Atualização em 2º Plano nos Ajustes do iPhone." }
    }

    func foreground() {
        refresh?.finish(false)
        Task { await updatePermission() }
    }

    private func runRefresh(_ task: BGAppRefreshTask) {
        guard canRefresh, UIApplication.shared.applicationState == .background else {
            task.setTaskCompleted(success: false)
            return
        }
        scheduleRefresh()
        let reader = UnreadRefresh(task: task)
        refresh = reader
        reader.start { [weak self, weak reader] snapshot in
            guard let self, let reader, self.refresh === reader, self.canRefresh else { return }
            self.receive(snapshot)
            await self.delivery?.value
        }
    }
}

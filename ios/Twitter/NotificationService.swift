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
    @Published private(set) var testStatus: String?
    @Published private(set) var lastRead: Date?
    @Published private(set) var backgroundAllowed = false
    private var testDate: Date?
    var canAsk: Bool { settings?.authorizationStatus == .notDetermined }
    var total: Int { state.total(for: preferences) }

    func openUnread() {
        destination = preferences.includes(.activity) && state.counts[.activity, default: 0] > 0 ? .activity : .messages
    }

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
        center.delegate = self
        settings = await center.notificationSettings()
        backgroundAllowed = UIApplication.shared.backgroundRefreshStatus == .available
        await checkTest()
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
        lastRead = snapshot.counts.isEmpty ? nil : Date()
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
                content.interruptionLevel = .active
                if preferences.badge { content.badge = NSNumber(value: state.badge(for: preferences)) }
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
        await updatePermission()
        guard preferences.enabled, preferences.alerts else { return }
        let now = Date()
        testDate = now
        testStatus = "Agendando…"
        center.removeDeliveredNotifications(withIdentifiers: ["twitter.test"])
        let content = UNMutableNotificationContent()
        content.title = "Teste do Twitter"
        content.body = "Os alertas locais estão funcionando."
        content.interruptionLevel = .active
        if preferences.sound { content.sound = .default }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: "twitter.test", content: content, trigger: trigger))
            await checkTest()
            Task {
                try? await Task.sleep(nanoseconds: 12_000_000_000)
                if testDate == now { await checkTest() }
            }
        } catch {
            testDate = nil
            testStatus = "O iOS recusou o teste. \(error.localizedDescription)"
        }
    }

    private func checkTest() async {
        guard let start = testDate else { return }
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()
        guard testDate == start else { return }
        if delivered.contains(where: { $0.request.identifier == "twitter.test" && $0.date >= start }) {
            testStatus = "O iOS registrou o teste na Central de Notificações."
            testDate = nil
        } else if pending.contains(where: { $0.identifier == "twitter.test" }) {
            testStatus = "O iOS aceitou o teste. Bloqueie a tela e aguarde 10 segundos."
        } else if start.timeIntervalSinceNow < -10 {
            testStatus = "O teste saiu da fila e não está na Central. Se não o dispensou, verifique Foco, Resumo Agendado e os ajustes abaixo."
            testDate = nil
        } else {
            testStatus = "O iOS recebeu o pedido. Bloqueie a tela por 10 segundos."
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
        if id == "twitter.test" {
            Task { @MainActor in
                testDate = nil
                testStatus = "Teste recebido e aberto."
                completionHandler()
            }
            return
        }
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

import BackgroundTasks
import SwiftUI
import UserNotifications

@MainActor
final class NotificationService: NSObject, UIApplicationDelegate, ObservableObject, UNUserNotificationCenterDelegate {
    private static let preferencesKey = "notifications.preferences"
    private static let countsKey = "notifications.counts"
    private let center = UNUserNotificationCenter.current()
    private static let historyKey = "notifications.events.v1"
    private var history = UserDefaults.standard.data(forKey: NotificationService.historyKey)
        .flatMap { try? JSONDecoder().decode(InteractionHistory.self, from: $0) } ?? InteractionHistory()
    private(set) var detailRoute: (account: String, path: String)?
    private var delivery: Task<Void, Never>?
    private var refresh: UnreadRefresh?

    @Published var preferences = NotificationPreferences() {
        didSet {
            guard preferences != oldValue else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(preferences), forKey: Self.preferencesKey)
            if !preferences.enabled { state = UnreadState(); detailRoute = nil; destination = nil }
            if !preferences.enabled || !preferences.alerts || preferences.details != oldValue.details ||
               preferences.activity != oldValue.activity || preferences.messages != oldValue.messages { clearEvents() }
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

    func clearRoute() { detailRoute = nil }

    func openUnread() {
        detailRoute = nil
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
        let profile = UNNotificationAction(identifier: "profile", title: "Abrir perfil", options: [.foreground])
        let status = UNNotificationAction(identifier: "status", title: "Abrir tweet", options: [.foreground])
        let chat = UNNotificationAction(identifier: "chat", title: "Abrir conversa", options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "twitter.profile", actions: [profile], intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: "twitter.status", actions: [status, profile], intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: "twitter.chat", actions: [chat, profile], intentIdentifiers: [], options: [])
        ])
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

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Resolve cold widget launches before the first home view can start networking.
        for context in options.urlContexts { QuickRoute.shared.link(context.url) }
        return UISceneConfiguration(name: nil, sessionRole: session.role)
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

    private func clearEvents() {
        center.removeDeliveredNotifications(withIdentifiers: history.seen)
        center.removePendingNotificationRequests(withIdentifiers: history.seen)
    }

    private func enqueue(_ event: Interaction) {
        let previous = delivery
        delivery = Task {
            await previous?.value
            let prefs = preferences
            guard event.account == state.account, prefs.alerts, prefs.includes(event.kind.inbox),
                  !prefs.details.muted.contains(event.kind) else { return }
            let content = UNMutableNotificationContent()
            content.title = event.kind.label + " · @" + event.owner
            content.body = event.actor
            let preview = event.kind.inbox == .messages ? prefs.details.privatePreview : prefs.details.preview
            if preview && !event.excerpt.isEmpty { content.body += "\n" + event.excerpt }
            content.interruptionLevel = .active
            content.threadIdentifier = prefs.details.grouped ? Interaction.digest(event.account + event.path) : event.id
            content.categoryIdentifier = event.kind.inbox == .messages ? "twitter.chat" :
                (event.kind == .follow || event.kind == .request ? "twitter.profile" : "twitter.status")
            content.userInfo = ["kind": event.kind.rawValue, "account": event.account, "path": event.path, "profile": event.profile]
            if prefs.sound { content.sound = .default }
            if prefs.badge { content.badge = NSNumber(value: state.badge(for: prefs)) }
            do {
                try await center.add(UNNotificationRequest(identifier: event.id, content: content, trigger: nil))
                if state.account != event.account || !preferences.alerts || !preferences.enabled {
                    center.removeDeliveredNotifications(withIdentifiers: [event.id])
                }
            } catch { feedback = "Não foi possível entregar o aviso no iPhone." }
        }
    }

    func receive(_ snapshot: UnreadState, events: [[String: Any]] = [], baseline: Bool = false) {
        guard preferences.enabled else { return }
        lastRead = snapshot.counts.isEmpty ? nil : Date()
        let previous = state
        var current = previous
        let increased = current.merge(snapshot, preferences: preferences)
        if previous.account != current.account || (current.counts.isEmpty && current.account == nil) {
            clearEvents()
            if detailRoute?.account != current.account { detailRoute = nil; destination = nil }
        }
        if previous != current { state = current }
        var detailed = Set<Inbox>()
        for entry in events.prefix(12) {
            guard let event = Interaction(entry, options: preferences.details), event.account == current.account else { continue }
            detailed.insert(event.kind.inbox)
            if history.accept(event, account: current.account, baseline: baseline || previous.account != current.account,
                              preferences: preferences) { enqueue(event) }
        }
        if !events.isEmpty { UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: Self.historyKey) }
        guard previous != current else { return }
        let decreased = Inbox.allCases.filter { (current.counts[$0] ?? 0) < (previous.counts[$0] ?? 0) }
        let generic = preferences.details.fallback ? increased.filter { !detailed.contains($0) } : []
        reconcile(generic, clearing: decreased)
        if current.counts.isEmpty && current.account == nil { destination = nil }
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
        if id.hasPrefix("twitter.event.") {
            let info = response.notification.request.content.userInfo
            let action = response.actionIdentifier
            guard [UNNotificationDefaultActionIdentifier, "profile", "status", "chat"].contains(action),
                  let type = info["kind"] as? String, let kind = Interaction.Kind(rawValue: type),
                  let account = info["account"] as? String,
                  let path = info[action == "profile" ? "profile" : "path"] as? String,
                  Interaction.valid(path, kind: action == "profile" ? .follow : kind) else {
                completionHandler()
                return
            }
            Task { @MainActor in
                if preferences.includes(kind.inbox), state.account == account {
                    detailRoute = (account, path)
                    destination = kind.inbox
                }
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
            if preferences.includes(inbox) { detailRoute = nil; destination = inbox }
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

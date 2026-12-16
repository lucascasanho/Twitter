import SwiftUI
import AVFAudio

@main
struct TwitterApp: App {
    @UIApplicationDelegateAdaptor(NotificationService.self) private var notifications
    @AppStorage("appearance") private var appearance = "system"

    init() {
        #if targetEnvironment(simulator) && ROUTING_TESTS
        if RoutingProbe.testsWebReview {
            UserDefaults.standard.set(true, forKey: "offeredNotificationsV2")
        } else {
            RoutingProbe.start()
        }
        #endif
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
    @StateObject private var review = ReviewModel()
    @State private var initialized = false
    @State private var completed = false

    var body: some View {
        ZStack {
            if initialized {
                ContentView(notifications: notifications, review: review)
            } else {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                VStack(spacing: 18) {
                    Image("TwitterBird").resizable().scaledToFit().frame(width: 64)
                    if completed {
                        Text("Tweet enviado").font(.headline)
                        Button("Abrir timeline") { completed = false; initialized = true }
                    }
                }
            }
            ComposerHost(entry: route.entry, review: review) { entry, sent in
                guard route.entry?.id == entry.id else { return }
                completed = sent && !initialized && entry.origin == .widget
                route.finish(entry.id)
                if !completed { initialized = true }
            }.frame(width: 0, height: 0)
        }
        .onOpenURL { url in
            #if targetEnvironment(simulator) && ROUTING_TESTS
            RoutingProbe.requests += 1
            #endif
            route.link(url)
        }
        .task {
            // A cold widget URL is recorded during scene connection. A regular
            // launch can mount the page even before SwiftUI publishes .active.
            if route.entry == nil && !completed { initialized = true }
        }
    }
}

// Keep the web page in its original hierarchy on a warm launch. A new request
// remains in QuickRoute until its owning scene can actually present the editor.
private struct ComposerHost: UIViewControllerRepresentable {
    let entry: QuickEntry?
    let review: ReviewModel
    let finish: (QuickEntry, Bool) -> Void

    func makeUIViewController(context: Context) -> Presenter { Presenter() }
    func updateUIViewController(_ controller: Presenter, context: Context) {
        controller.request = self
        controller.presentIfReady()
    }

    final class Presenter: UIViewController {
        var request: ComposerHost?
        private var showing: UUID?
        private var checked: UUID?
        private var waiting = false

        override func viewDidLoad() {
            super.viewDidLoad()
            for name in [UIScene.didActivateNotification, UIWindow.didBecomeKeyNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(presentIfReady), name: name, object: nil)
            }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            presentIfReady()
        }

        @objc func presentIfReady() {
            guard let request, let entry = request.entry, showing == nil, !waiting,
                  let window = viewIfLoaded?.window, window.windowScene?.activationState == .foregroundActive,
                  var top = window.rootViewController else { return }
            while let next = top.presentedViewController { top = next }
            if let transition = top.transitionCoordinator, top.isBeingDismissed || top.isBeingPresented {
                waiting = true
                if transition.animate(alongsideTransition: nil, completion: { [weak self] _ in
                    self?.waiting = false
                    self?.presentIfReady()
                }) { return }
                waiting = false
            }
            guard top.viewIfLoaded?.window === window else { return }
            if entry.origin == .widget, checked != entry.id {
                checked = entry.id
                waiting = true
                if request.review.resumeEditor({ [weak self] resumed in
                    guard let self else { return }
                    self.waiting = false
                    if resumed { self.request?.finish(entry, false) }
                    else { self.presentIfReady() }
                }) { return }
                waiting = false
            }
            showing = entry.id
            let editor = QuickComposer(entry: entry) { [weak self, weak top] sent in
                guard let self, self.showing == entry.id else { return }
                top?.dismiss(animated: true) {
                    self.request?.finish(entry, sent)
                    self.showing = nil
                }
            }
            let host = DraftHostingController(rootView: editor)
            host.overrideUserInterfaceStyle = window.traitCollection.userInterfaceStyle
            host.modalPresentationStyle = .fullScreen
            host.isModalInPresentation = true
            top.present(host, animated: false)
        }
    }
}

// The UIKit-created host does not inherit the SwiftUI scene's environment.
// Keep the cover tied to the actual window scene that displays this editor.
private final class DraftHostingController: UIHostingController<QuickComposer> {
    private let privacyCover = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        privacyCover.backgroundColor = .systemBackground
        privacyCover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        privacyCover.isUserInteractionEnabled = false
        privacyCover.accessibilityElementsHidden = true
        privacyCover.accessibilityIdentifier = "QuickDraftPrivacyCover"
        for name in [UIScene.didEnterBackgroundNotification, UIScene.willEnterForegroundNotification,
                     UIScene.didActivateNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(sceneChanged(_:)), name: name, object: nil)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if view.window?.windowScene?.activationState != .background { privacyCover.removeFromSuperview() }
    }

    @objc private func sceneChanged(_ notification: Notification) {
        guard let scene = notification.object as? UIWindowScene, scene === viewIfLoaded?.window?.windowScene else { return }
        if notification.name == UIScene.didEnterBackgroundNotification {
            privacyCover.frame = view.bounds
            view.addSubview(privacyCover)
        } else {
            privacyCover.removeFromSuperview()
        }
    }
}

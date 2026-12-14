import Network
import UIKit
import WebKit

/// Only the foreground web view may promote nearby CDN thumbnails.
@MainActor
final class PreloadPolicy {
    private let monitor = NWPathMonitor()
    private weak var view: WKWebView?
    private var wifi = false
    private var pressure = false
    private var online = false
    var fastConnection: Bool { wifi }
    var mayRead: Bool {
        let process = ProcessInfo.processInfo
        return online && !pressure && !process.isLowPowerModeEnabled && process.thermalState == .nominal
    }

    func start(_ webView: WKWebView) {
        view = webView
        monitor.pathUpdateHandler = { [weak self] path in
            let allow = path.status == .satisfied && path.usesInterfaceType(.wifi)
                && !path.isExpensive && !path.isConstrained
            Task { @MainActor in
                self?.online = path.status == .satisfied && !path.isConstrained
                self?.wifi = allow
                self?.apply()
            }
        }
        monitor.start(queue: DispatchQueue(label: "social.espelunca.twitter.path"))
        for name in [UIApplication.didReceiveMemoryWarningNotification, UIApplication.didBecomeActiveNotification,
                     UIApplication.willResignActiveNotification, ProcessInfo.thermalStateDidChangeNotification,
                     Notification.Name.NSProcessInfoPowerStateDidChange] {
            NotificationCenter.default.addObserver(self, selector: #selector(changed(_:)), name: name, object: nil)
        }
    }

    @objc private func changed(_ note: Notification) {
        if note.name == UIApplication.didReceiveMemoryWarningNotification { pressure = true }
        if note.name == UIApplication.didBecomeActiveNotification { pressure = false }
        apply(paused: note.name == UIApplication.willResignActiveNotification)
    }

    func apply(paused: Bool = false) {
        let process = ProcessInfo.processInfo
        let allow = wifi && !paused && !pressure && UIApplication.shared.applicationState == .active
            && !process.isLowPowerModeEnabled && process.thermalState == .nominal
        view?.evaluateJavaScript("window.classicNavigation?.configure(\(allow),\(pressure))",
                                 in: nil, in: .defaultClient, completionHandler: nil)
    }

    deinit {
        monitor.cancel()
        NotificationCenter.default.removeObserver(self)
    }
}

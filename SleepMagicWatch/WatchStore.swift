import Foundation
import WatchConnectivity
import WidgetKit

/// Watch side of the iPhone link: receives the newest `WatchPayload`, keeps it in the App
/// Group for the complications, and publishes it to the views.
@MainActor
final class WatchStore: NSObject, ObservableObject {
    static let shared = WatchStore()

    @Published private(set) var payload: WatchPayload? = WatchDemo.payload ?? WatchPayload.load()

    func activate() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        if s.activationState != .activated { s.activate() }
    }

    fileprivate func apply(_ incoming: WatchPayload?, cleared: Bool) {
        if cleared {
            payload = nil
            WatchPayload.clear()
        } else if let p = incoming, p != payload {
            payload = p
            p.save()
        } else {
            return
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

extension WatchStore: WCSessionDelegate {
    nonisolated private static func read(_ context: [String: Any]) -> (WatchPayload?, Bool) {
        if context[WatchPayload.clearKey] != nil { return (nil, true) }
        guard let data = context[WatchPayload.contextKey] as? Data else { return (nil, false) }
        return (WatchPayload.decode(data), false)
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let (p, cleared) = Self.read(session.receivedApplicationContext)
        guard p != nil || cleared else { return }
        Task { @MainActor in WatchStore.shared.apply(p, cleared: cleared) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let (p, cleared) = Self.read(applicationContext)
        Task { @MainActor in WatchStore.shared.apply(p, cleared: cleared) }
    }
}

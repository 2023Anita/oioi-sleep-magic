import Foundation
import WatchConnectivity

/// iPhone side of the Apple Watch link. Keeps the newest `WatchPayload` and hands it to the
/// watch as the application context (the system delivers only the latest one, whenever the
/// watch app next runs). No network: WatchConnectivity is a direct phone-to-watch channel.
final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()

    private var pending: [String: Any]?

    func activate() {
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        if s.activationState != .activated { s.activate() }
    }

    func publish(_ payload: WatchPayload) {
        guard let data = payload.encoded() else { return }
        send([WatchPayload.contextKey: data])
    }

    /// Settings → Delete data: the watch forgets last night too.
    func clear() {
        send([WatchPayload.clearKey: Date().timeIntervalSince1970])
    }

    private func send(_ context: [String: Any]) {
        DispatchQueue.main.async {
            self.pending = context
            self.activate()
            self.flush()
        }
    }

    private func flush() {
        guard WCSession.isSupported(), let context = pending else { return }
        let s = WCSession.default
        guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }
        do {
            try s.updateApplicationContext(context)
            pending = nil
        } catch {
            // Kept in `pending`; retried on the next activation or watch-state change.
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.flush() }
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.flush() }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
}

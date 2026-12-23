import Foundation
import PlatewiseKit
import WatchConnectivity

/// The Watch's side of the connection. Hands over what the iPhone sends; sends finished workouts until the iPhone confirms them.
@MainActor
final class PhoneLink: NSObject {
    var onActivated: () -> Void = {}
    var onPayload: (Data) -> Void = { _ in }
    var onReceived: (String) -> Void = { _ in }

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    private var ready: Bool { WCSession.isSupported() && WCSession.default.activationState == .activated }
    /// Nothing is waiting to be handed to the delegate.
    var idle: Bool { ready && !WCSession.default.hasContentPending }

    /// Queued by the system and delivered when the iPhone is near, even if this app is closed.
    func send(_ s: Session) {
        guard ready, let data = WatchWire.pack(s) else { return }
        let queued = WCSession.default.outstandingUserInfoTransfers.contains { $0.userInfo[WatchWire.id] as? String == s.id }
        if !queued { _ = WCSession.default.transferUserInfo([WatchWire.session: data, WatchWire.id: s.id]) }
    }
    func askForData() {
        guard ready, !WCSession.default.outstandingUserInfoTransfers.contains(where: { $0.userInfo[WatchWire.need] != nil }) else { return }
        _ = WCSession.default.transferUserInfo([WatchWire.need: true])
    }
    /// Tells the iPhone which version of its data is in use here.
    func confirm(_ sentAt: Millis) {
        if ready { try? WCSession.default.updateApplicationContext([WatchWire.applied: sentAt]) }
    }
    private func activated() {
        guard ready else { return }
        // Something may have arrived while the app was not running.
        if let data = WCSession.default.receivedApplicationContext[WatchWire.payload] as? Data { onPayload(data) }
        onActivated()
    }
}

// Called on a background thread. Values are read here and handed to the main actor.
extension PhoneLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        Task { @MainActor in self.activated() }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext[WatchWire.payload] as? Data else { return }
        Task { @MainActor in self.onPayload(data) }
    }
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        // The system deletes the file when this returns.
        guard let data = try? Data(contentsOf: file.fileURL) else { return }
        Task { @MainActor in self.onPayload(data) }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let id = userInfo[WatchWire.received] as? String else { return }
        Task { @MainActor in self.onReceived(id) }
    }
}

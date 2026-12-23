import Foundation
import PlatewiseKit
import UIKit
import WatchConnectivity

/// The iPhone's side of the connection. Sends routines and recent history, takes in workouts finished on the Watch.
@MainActor
final class WatchLink: NSObject {
    var payload: () -> WatchPayload? = { nil }
    /// Saves a workout; true once it is safely stored.
    var receive: (Session) -> Bool = { _ in false }
    var onStatus: (_ paired: Bool, _ installed: Bool) -> Void = { _, _ in }
    /// When the data the Watch now uses was sent.
    var onApplied: (Date) -> Void = { _ in }
    var onLive: (LiveMessage) -> Void = { _ in }
    /// Runs before the app may be suspended again after a message in the background.
    var settle: () async -> Void = {}
    var onReachable: (Bool) -> Void = { _ in }
    /// A message of the live workout did not get through.
    var onLiveFailed: () -> Void = {}
    /// When everything was last deleted.
    var wipedAt: () -> Double? = { nil }
    private var dirty = true
    private var delay: Task<Void, Never>?
    /// Apple documents that there is a size limit but not what it is. Small payloads go as application context, which replaces the last one;
    /// bigger ones, or any that are refused, go as a file.
    private let contextLimit = 50_000

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    /// Waits for a quiet moment, since edits come in bursts.
    func sendSoon() {
        dirty = true
        delay?.cancel()
        delay = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { self?.send() }
        }
    }
    func sendIfNeeded() { if dirty { send() } }
    func send() {
        delay?.cancel(); delay = nil
        dirty = true
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let wipe: [String: Any] = wipedAt().map { [WatchWire.wipe: $0] } ?? [:]
        guard let p = payload(), let data = WatchWire.pack(p) else {
            if !wipe.isEmpty {
                for old in session.outstandingFileTransfers { old.cancel() }
                do { try session.updateApplicationContext(wipe); dirty = false } catch {}
            }
            return
        }
        for old in session.outstandingFileTransfers { old.cancel() }
        if data.count <= contextLimit {
            do { try session.updateApplicationContext(wipe.merging([WatchWire.payload: data]) { $1 }); dirty = false; return } catch {}
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("watch-\(UUID().uuidString)")
        do { try data.write(to: file, options: .atomic) } catch { return }
        _ = session.transferFile(file, metadata: wipe.merging([WatchWire.payload: true]) { $1 })
        dirty = false
    }
    func sendLive(_ m: LiveMessage, _ how: LiveDelivery) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        WatchWire.send(m, how) { [weak self] in self?.onLiveFailed() }
    }
    func confirm(_ id: String) { if WCSession.default.activationState == .activated { _ = WCSession.default.transferUserInfo([WatchWire.received: id]) } }
    /// Keeps the app awake until the change is saved and shown on the Lock Screen.
    private func takeLive(_ m: LiveMessage) async {
        let task = UIApplication.shared.beginBackgroundTask(withName: "live workout", expirationHandler: nil)
        onLive(m)
        await settle()
        if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
    }
    private func activated() { readStatus(); send(); onReachable(WCSession.default.isReachable) }
    private func readStatus() {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        onStatus(session.isPaired, session.isWatchAppInstalled)
        if let at = session.receivedApplicationContext[WatchWire.applied] as? Double { onApplied(at.date) }
    }
    private func take(_ data: Data) {
        guard let s = WatchWire.unpack(Session.self, data), receive(s) else { return }
        // The Watch keeps a workout and sends it again until this arrives.
        confirm(s.id)
        // At once: this may be a short background launch.
        send()
    }
    private func fileFailed() { dirty = true }
}

// Called on a background thread. Values are read here and handed to the main actor.
extension WatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        Task { @MainActor in self.activated() }
    }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    /// The lifter switched to another Watch.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
    /// Paired, or the Watch app was installed.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in self.activated() } }
    nonisolated func sessionReachabilityDidChange(_ session: WCSession) { Task { @MainActor in self.readStatus(); self.sendIfNeeded(); self.onReachable(WCSession.default.isReachable) } }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        let live = WatchWire.liveMessage(message)
        // Answering last tells the system that this app is still busy.
        Task { @MainActor in
            if let live { await self.takeLive(live) }
            replyHandler([:])
        }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in self.readStatus() }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let data = userInfo[WatchWire.session] as? Data
        let need = userInfo[WatchWire.need] != nil
        let live = WatchWire.liveMessage(userInfo)
        Task { @MainActor in
            if let live { await self.takeLive(live) }
            if let data { self.take(data) }
            if need { self.send() }
        }
    }
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?) {
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
        let replaced = !session.outstandingFileTransfers.isEmpty
        if error != nil && !replaced { Task { @MainActor in self.fileFailed() } }
    }
}

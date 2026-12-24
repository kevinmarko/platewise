import Foundation
import PlatewiseKit
import WatchConnectivity

/// How the iPhone and the Watch talk. This file exists twice, in App/Support and in Watch: keep both the same.
enum WatchWire {
    // iPhone to Watch
    static let payload = "payload"      // application context or file: compressed WatchPayload
    static let received = "received"    // user info: id of a workout the iPhone has saved
    static let wipe = "wipe"            // with every payload, or alone: when "Delete Everything" was last used
    // Watch to iPhone
    static let session = "session"      // user info: compressed Session, with its id under "id"
    static let id = "id"
    static let need = "need"            // user info: the Watch has no data yet
    static let applied = "applied"      // application context: sentAt of the payload the Watch now uses
    // Both ways
    static let live = "live"            // message or user info: compressed LiveMessage, with its key under "id". Older versions ignore it.

    /// Messages are fast but need both apps running (the Watch can wake the iPhone app, not the other way round). User info is slow but always arrives.
    /// `failed` runs when a message that matters did not get through.
    @MainActor static func send(_ m: LiveMessage, _ how: LiveDelivery, failed: @escaping @MainActor () -> Void) {
        let session = WCSession.default
        guard let data = pack(m) else { return }
        let info: [String: Any] = [live: data, id: m.key]
        if session.isReachable && how != .queued {
            let matters = how == .sure
            session.sendMessage(info, replyHandler: { _ in }, errorHandler: { _ in if matters { Task { @MainActor in failed() } } })
        } else if how != .ifReachable {
            for old in session.outstandingUserInfoTransfers where old.userInfo[live] != nil && old.userInfo[id] as? String == m.key { old.cancel() }
            _ = session.transferUserInfo(info)
        }
    }
    static func liveMessage(_ info: [String: Any]) -> LiveMessage? { (info[live] as? Data).flatMap { unpack(LiveMessage.self, $0) } }

    static func pack<T: Encodable>(_ value: T) -> Data? {
        guard let json = try? JSONEncoder().encode(value), let small = try? (json as NSData).compressed(using: .zlib) else { return nil }
        return small as Data
    }
    static func unpack<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        guard let json = try? (data as NSData).decompressed(using: .zlib) else { return nil }
        return try? JSONDecoder().decode(type, from: json as Data)
    }
}

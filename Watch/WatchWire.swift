import Foundation

/// How the iPhone and the Watch talk. This file exists twice, in App/Support and in Watch: keep both the same.
enum WatchWire {
    // iPhone to Watch
    static let payload = "payload"      // application context or file: compressed WatchPayload
    static let received = "received"    // user info: id of a workout the iPhone has saved
    // Watch to iPhone
    static let session = "session"      // user info: compressed Session, with its id under "id"
    static let id = "id"
    static let need = "need"            // user info: the Watch has no data yet
    static let applied = "applied"      // application context: sentAt of the payload the Watch now uses

    static func pack<T: Encodable>(_ value: T) -> Data? {
        guard let json = try? JSONEncoder().encode(value), let small = try? (json as NSData).compressed(using: .zlib) else { return nil }
        return small as Data
    }
    static func unpack<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        guard let json = try? (data as NSData).decompressed(using: .zlib) else { return nil }
        return try? JSONDecoder().decode(type, from: json as Data)
    }
}

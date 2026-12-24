import Foundation

/// Plain JSON files, one per workout, each written atomically: a crash can never damage more than the write in progress.
public struct Storage: Sendable {
    public let root: URL
    public init(root: URL) {
        self.root = root
        try? FileManager.default.createDirectory(at: root.appendingPathComponent("sessions"), withIntermediateDirectories: true)
    }
    public static func standard() -> Storage {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return Storage(root: base.appendingPathComponent("Platewise"))
    }
    func url(_ name: String) -> URL { root.appendingPathComponent(name + ".json") }
    func sessionURL(_ id: String) -> URL { root.appendingPathComponent("sessions").appendingPathComponent(safe(id) + ".json") }
    private func safe(_ id: String) -> String { String(id.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") ? $0 : "_" }) }

    func save<T: Encodable>(_ value: T, to url: URL) throws { try JSONEncoder().encode(value).write(to: url, options: .atomic) }
    /// A file that cannot be read is set aside, never overwritten.
    func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if let v = try? JSONDecoder().decode(type, from: data) { return v }
        try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("unreadable-\(Int(nowMs()))"))
        return nil
    }
    func remove(_ url: URL) { try? FileManager.default.removeItem(at: url) }
    func loadSessions() -> [Session] {
        let dir = root.appendingPathComponent("sessions")
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { load(Session.self, from: $0) }
    }
}

/// Same shape as the web app's backup file.
struct BackupFile: Codable {
    struct Tables: Codable { var profile: [Profile]; var routines: [Routine]; var sessions: [Session]; var customExercises: [Exercise]; var bodyMetrics: [BodyMetric]
        /// iPhone only, and left out when empty so the file is the same as before.
        var bodyMeasurements: [BodyMeasurement]? }
    var app: String, version: Int, exportedAt: Millis?, data: Tables
}
public struct BackupProblem: LocalizedError, Equatable { public var message: String; public var errorDescription: String? { message } }

/// What the iPhone sends to the Watch: enough history for the Watch to suggest weights by itself.
public struct WatchPayload: Codable, Sendable {
    public var profile: Profile
    public var routines: [Routine]
    public var customExercises: [Exercise]
    public var sessions: [Session]
    public var sentAt: Millis

    /// Whether this is newer than the data in use, sent at `last`. Data read back at launch (`stored`) must really be newer;
    /// data just delivered may also be far older, which means the iPhone's clock was set back.
    public func replaces(dataSentAt last: Millis, stored: Bool) -> Bool { sentAt > last || (!stored && last - sentAt > dayMs) }
}

enum CSV {
    /// Text that a spreadsheet would run as a formula is neutralised.
    static func field(_ s: String) -> String {
        let t = s.first.map { "=+-@\t\r".contains($0) } == true ? "'" + s : s
        return t.contains(where: { ",\"\r\n;".contains($0) }) ? "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : t
    }
}

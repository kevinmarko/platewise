import Foundation

/// Everything the Home Screen and Lock Screen widgets show. The app writes it into the App Group; the widget only reads it.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public struct Next: Codable, Equatable, Sendable {
        public var routineId: String, dayId: String
        public var title: String
        public var routineName: String
        /// Names, in order.
        public var exercises: [String]
        public var minutes: Int
        public init(routineId: String, dayId: String, title: String, routineName: String, exercises: [String], minutes: Int) {
            self.routineId = routineId; self.dayId = dayId; self.title = title; self.routineName = routineName; self.exercises = exercises; self.minutes = minutes
        }
    }
    public struct Active: Codable, Equatable, Sendable {
        public var name: String
        public var startedAt: Millis
        public init(name: String, startedAt: Millis) { self.name = name; self.startedAt = startedAt }
    }
    /// The week as seen from one moment. Days run Monday to Sunday.
    public struct Week: Equatable, Sendable {
        public var done: Int
        public var trained: [Bool]
        /// 0 = Monday.
        public var today: Int
    }

    /// False until setup is finished.
    public var ready: Bool
    public var next: Next?
    /// The ready-made routine for Today is held back by the health answers.
    public var held: Bool
    public var active: Active?
    public var weeklyGoal: Int
    /// Start times of recent finished workouts, so the widget can count any week it is shown in.
    public var workouts: [Millis]
    public var accent: Accent

    public init(ready: Bool, next: Next? = nil, held: Bool = false, active: Active? = nil, weeklyGoal: Int = 3, workouts: [Millis] = [], accent: Accent = .lime) {
        self.ready = ready; self.next = next; self.held = held; self.active = active; self.weeklyGoal = weeklyGoal; self.workouts = workouts; self.accent = accent
    }

    public func week(at now: Date, calendar: Calendar = .current) -> Week {
        let start = weekStart(now.ms, calendar: calendar).date
        // Calendar days, not 24 hours: a week with a clock change is shorter or longer.
        let edges: [Millis] = (0...7).map { (calendar.date(byAdding: .day, value: $0, to: start) ?? start).ms }
        let mine = workouts.filter { $0 >= edges[0] && $0 < edges[7] }
        let trained = (0..<7).map { i in mine.contains { $0 >= edges[i] && $0 < edges[i + 1] } }
        let today = (0..<7).last { now.ms >= edges[$0] } ?? 0
        return Week(done: mine.count, trained: trained, today: today)
    }

    /// Now, then each of the next `days` midnights. A new week always starts at one of them.
    public static func timelineDates(from now: Date, days: Int = 7, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return [now] + (1...max(1, days)).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    // MARK: File
    public static let fileName = "widget.json"
    public static func read(from folder: URL) -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
    /// True when the file changed, which is when the widgets need reloading.
    @discardableResult public func write(to folder: URL) -> Bool {
        if WidgetSnapshot.read(from: folder) == self { return false }
        guard let data = try? JSONEncoder().encode(self) else { return false }
        do { try data.write(to: folder.appendingPathComponent(Self.fileName), options: .atomic) } catch { return false }
        return true
    }
}

public extension AppModel {
    func widgetSnapshot() -> WidgetSnapshot {
        guard let p = profile else { return WidgetSnapshot(ready: false) }
        var next: WidgetSnapshot.Next?
        if let r = todayRoutine, let d = RoutineLogic.nextDay(r, sessions: sessions), !d.exercises.isEmpty {
            next = .init(routineId: r.id, dayId: d.id, title: r.title(of: d), routineName: r.name,
                         exercises: d.exercises.map { name($0.exerciseId) }, minutes: Coach.estimateMinutes(d.exercises))
        }
        return WidgetSnapshot(ready: true, next: next, held: todayRoutineHeld,
                              active: active.map { .init(name: $0.name, startedAt: $0.startedAt) },
                              weeklyGoal: p.daysPerWeek, workouts: sessions.prefix(30).map(\.startedAt), accent: p.accent ?? .lime)
    }
    /// True when Today has a ready-made routine that the health answers hold back.
    var todayRoutineHeld: Bool { routine(profile?.activeRoutineId)?.coachId != nil && screening?.status == .refer }
}

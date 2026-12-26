import Foundation

// "Monthly Summary" and "Routine Progress" on the Progress tab.
// Only done sets that are not warm-ups count. A measure this file does not know is left out,
// never read as reps.

/// A date as words, so the sentences here follow the calendar that was asked for.
struct DayWords {
    let calendar: Calendar

    private func symbol(_ list: [String], _ date: Date) -> String {
        let i = calendar.component(.month, from: date) - 1
        return list.indices.contains(i) ? list[i] : ""
    }
    func month(_ date: Date) -> String { symbol(calendar.monthSymbols, date) }
    func shortMonth(_ date: Date) -> String { symbol(calendar.shortMonthSymbols, date) }
    /// "Oct 1", with the year when it is not this one.
    func day(_ t: Millis, now: Millis) -> String {
        let date = t.date
        let out = "\(shortMonth(date)) \(calendar.component(.day, from: date))"
        let year = calendar.component(.year, from: date)
        return year == calendar.component(.year, from: now.date) ? out : "\(out), \(year)"
    }
}

/// One calendar month next to the month before it.
public struct MonthReview: Hashable, Sendable {
    public static let listLimit = 5

    public struct Item: Identifiable, Hashable, Sendable {
        public var id: String
        public var name: String
        public var value: String
        /// "2 more than November"; nil when there is nothing to compare with.
        public var change: String?
    }

    /// "December So Far" for the month in progress, else "November 2026".
    public var heading: String
    /// Said instead of the numbers when the month has no workouts.
    public var emptyText: String?
    /// What the numbers are compared with, or why they are not.
    public var comparisonText: String
    public var totals: [Item] = []
    public var muscles: [Item] = []
    public var exercises: [Item] = []

    /// The first day of every month from the first workout to now, newest first.
    public static func months(sessions: [Session], now: Millis, calendar: Calendar = .current) -> [Date] {
        func start(_ t: Millis) -> Date { calendar.dateInterval(of: .month, for: t.date)?.start ?? calendar.startOfDay(for: t.date) }
        var month = start(now)
        let first = sessions.filter { $0.endedAt != nil }.map(\.startedAt).min().map(start) ?? month
        var out = [month]
        while month > first, let before = calendar.date(byAdding: .month, value: -1, to: month) {
            month = before
            out.append(month)
        }
        return out
    }

    private struct Numbers {
        var workouts = 0
        var minutes = 0
        var sets = 0
        var volumeKg = 0.0
        var records = 0
        var muscles: [Muscle: Double] = [:]
        /// By exercise id: workouts it was in, and sets.
        var exercises: [String: (workouts: Int, sets: Int)] = [:]

        init(_ sessions: [Session], records events: [PersonalRecord], library: [String: Exercise]) {
            workouts = sessions.count
            for s in sessions {
                minutes += max(0, Int((((s.endedAt ?? s.startedAt) - s.startedAt) / 60_000).rounded()))
                var seen: [String: Int] = [:]
                for entry in s.exercises {
                    let done = entry.sets.filter(Coach.isHardSet)
                    guard !done.isEmpty else { continue }
                    sets += done.count
                    seen[entry.exerciseId, default: 0] += done.count
                    guard let ex = library[entry.exerciseId], Self.known(ex.measure) else { continue }
                    for c in Coach.credit(ex) { muscles[c.muscle, default: 0] += Double(done.count) * c.credit }
                    // A number on an assisted machine or a band is not weight moved.
                    if ex.measure == .reps && !Coach.isAssisted(ex) && !Coach.isBand(ex) {
                        let hands: Double = ex.loading == .perHand ? 2 : 1
                        volumeKg += done.reduce(0) { $0 + $1.weightKg * Double($1.reps) } * hands
                    }
                }
                for (id, n) in seen {
                    let old = exercises[id] ?? (0, 0)
                    exercises[id] = (old.workouts + 1, old.sets + n)
                }
            }
            let ids = Set(sessions.map(\.id))
            records = events.filter { r in ids.contains(r.sessionId) && library[r.exerciseId].map { Self.known($0.measure) } == true }.count
        }
        static func known(_ m: Measure) -> Bool { m == .reps || m == .seconds }
    }

    /// `month` is any moment in the month. `records` saves working them out again.
    public init(month: Date, sessions: [Session], library: [Exercise], unit: WeightUnit, now: Millis, records: [PersonalRecord]? = nil, calendar: Calendar = .current) {
        let words = DayWords(calendar: calendar)
        let start = calendar.dateInterval(of: .month, for: month)?.start ?? calendar.startOfDay(for: month)
        let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        let beforeStart = calendar.date(byAdding: .month, value: -1, to: start) ?? start
        let current = now >= start.ms && now < end.ms

        // The month in progress is held against the same days of the month before, not all of it.
        let today = calendar.component(.day, from: now.date)
        let beforeLength = calendar.range(of: .day, in: .month, for: beforeStart)?.count ?? 30
        let partial = current && today < beforeLength
        let beforeEnd = partial ? calendar.date(byAdding: .day, value: today, to: beforeStart) ?? start : start
        let beforeName = partial
            ? "\(words.shortMonth(beforeStart)) \(today == 1 ? "1" : "1 to \(today)")"
            : words.month(beforeStart)

        let name = words.month(start)
        heading = current ? "\(name) So Far" : "\(name) \(calendar.component(.year, from: start))"

        let finished = sessions.filter { $0.endedAt != nil }
        let these = finished.filter { $0.startedAt >= start.ms && $0.startedAt < end.ms }
        let those = finished.filter { $0.startedAt >= beforeStart.ms && $0.startedAt < beforeEnd.ms }
        let first = finished.map(\.startedAt).min()

        if these.isEmpty { emptyText = current ? "No workouts in \(name) yet." : "No workouts in \(name)." }

        let comparable = !those.isEmpty
        if comparable {
            var text: String
            if partial { text = "\(name) is not over, so it is compared with \(beforeName)." }
            else if current { text = "\(name) is not over. It is compared with all of \(beforeName)." }
            else { text = "Compared with \(beforeName)." }
            if let first, first >= beforeStart.ms, calendar.component(.day, from: first.date) > 7 {
                text += " Your first workout here was on \(words.day(first, now: now)), so \(words.month(beforeStart)) is not a full month."
            }
            comparisonText = text
        } else if let first, first >= start.ms {
            comparisonText = "This is your first month of workouts, so there is nothing to compare with yet."
        } else {
            let when = partial ? "from \(beforeName)" : "in \(beforeName)"
            comparisonText = "You logged no workouts \(when), so there is nothing to compare with."
        }
        guard !these.isEmpty else { return }

        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let events = records ?? Coach.personalRecords(finished, library: library)
        let a = Numbers(these, records: events, library: byId)
        let b = Numbers(those, records: events, library: byId)

        func change(_ now: Double, _ before: Double, _ more: String, _ less: String, _ say: (Double) -> String) -> String? {
            guard comparable else { return nil }
            let d = now - before
            return abs(d) < 0.01 ? "Same as \(beforeName)" : "\(say(abs(d))) \(d > 0 ? more : less) than \(beforeName)"
        }
        func whole(_ v: Double) -> String { Int(v.rounded()).formatted() }
        func time(_ v: Double) -> String {
            let min = Int(v)
            return min < 60 ? "\(min) min" : "\(min / 60) h \(min % 60) min"
        }
        func row(_ id: String, _ label: String, _ value: String, _ change: String?) -> Item {
            Item(id: id, name: label, value: value, change: change)
        }

        totals = [
            row("workouts", "Workouts", "\(a.workouts)", change(Double(a.workouts), Double(b.workouts), "more", "fewer", whole)),
            row("time", "Time", time(Double(a.minutes)), change(Double(a.minutes), Double(b.minutes), "more", "less", time)),
            row("sets", "Sets", "\(a.sets)", change(Double(a.sets), Double(b.sets), "more", "fewer", whole))
        ]
        let weight = fromKg(a.volumeKg, unit).rounded(), weightBefore = fromKg(b.volumeKg, unit).rounded()
        if weight > 0 || weightBefore > 0 {
            func amount(_ v: Double) -> String { "\(whole(v)) \(unit.rawValue)" }
            totals.append(row("weight", "Total weight", amount(weight), change(weight, weightBefore, "more", "less", amount)))
        }
        totals.append(row("records", "Records set", "\(a.records)", change(Double(a.records), Double(b.records), "more", "fewer", whole)))

        func sets(_ v: Double) -> String { "\(numText(v)) \(v == 1 ? "set" : "sets")" }
        muscles = a.muscles.sorted { x, y in x.value != y.value ? x.value > y.value : x.key.label < y.key.label }
            .prefix(Self.listLimit)
            .map { m in row(m.key.rawValue, m.key.label, sets(m.value), change(m.value, b.muscles[m.key] ?? 0, "more", "fewer", numText)) }

        func title(_ id: String) -> String { byId[id]?.name ?? "Removed exercise" }
        exercises = a.exercises.sorted { x, y in
            if x.value.workouts != y.value.workouts { return x.value.workouts > y.value.workouts }
            if x.value.sets != y.value.sets { return x.value.sets > y.value.sets }
            return title(x.key) < title(y.key)
        }
        .prefix(Self.listLimit)
        .map { e in
            row(e.key, title(e.key), plural(e.value.workouts, "workout"),
                change(Double(e.value.workouts), Double(b.exercises[e.key]?.workouts ?? 0), "more", "fewer", whole))
        }
    }
}

/// How each exercise of a routine has moved since it was first done in that routine.
public struct RoutineProgress: Hashable, Sendable {
    public enum Metric: Hashable, Sendable {
        /// Estimated 1-rep max.
        case estimate
        /// Most reps in one set.
        case reps
        /// Longest set.
        case time
        /// Least assistance on an assisted machine; lower is more work.
        case assistance
        /// Longest time of a run, ride or other cardio, charted in minutes.
        case cardio
        /// Longest distance, for cardio that was only ever logged by distance.
        case distance
    }
    /// The best set of one workout.
    public struct Point: Identifiable, Hashable, Sendable {
        /// The session it came from.
        public var id: String
        public var at: Millis
        /// In display units, reps, seconds or minutes.
        public var value: Double
        public var weightKg: Double
        public var setText: String
        public var day: String
    }
    public struct Item: Identifiable, Hashable, Sendable {
        /// The exercise id.
        public var id: String
        public var name: String
        public var metric: Metric
        /// What the chart shows.
        public var measureName: String
        /// Unit for chart values: "lb", "reps", "seconds", "minutes" or a distance unit.
        public var unitName: String
        /// Oldest first.
        public var points: [Point]
        public var sentences: [String]
    }

    public var intro: String
    public var items: [Item] = []
    /// Anything left out that the lifter should know about.
    public var note: String?

    /// The routine to show first: Today's if it has been done, else the last one done.
    public static func defaultRoutine(_ routines: [Routine], sessions: [Session], activeId: String?) -> String? {
        let done = Set(sessions.compactMap(\.routineId))
        if let activeId, done.contains(activeId), routines.contains(where: { $0.id == activeId }) { return activeId }
        let latest = sessions.sorted { $0.startedAt > $1.startedAt }
            .first { s in routines.contains { $0.id == s.routineId } }
        return latest?.routineId ?? routines.first { $0.id == activeId }?.id ?? routines.first?.id
    }

    public init(routine: Routine, sessions: [Session], library: [Exercise], unit: WeightUnit, now: Millis, calendar: Calendar = .current) {
        let words = DayWords(calendar: calendar)
        let byId = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let all = sessions.filter { $0.routineId == routine.id && $0.endedAt != nil }.sorted { $0.startedAt < $1.startedAt }
        // A deliberately easy week would read as going backwards.
        let regular = all.filter { $0.isDeload != true }
        let used = regular.isEmpty ? all : regular
        if used.count < all.count { note = "Deload workouts are left out." }

        guard let start = all.first else {
            intro = "You have not done this routine yet. After two workouts with it, you can see how each exercise has moved."
            return
        }
        let since = words.day(start.startedAt, now: now)
        intro = all.count == 1 ? "You have done this routine once, on \(since)." : "You have done this routine \(all.count) times since \(since)."

        var seen = Set<String>()
        for re in routine.days.flatMap(\.exercises) where seen.insert(re.exerciseId).inserted {
            guard let ex = byId[re.exerciseId], let item = Self.item(ex, used, unit: unit, now: now, words: words) else { continue }
            items.append(item)
        }
        if items.isEmpty { note = "None of the exercises in this routine can be charted here." }
    }

    /// nil when the measure is one this screen does not know.
    private static func item(_ ex: Exercise, _ sessions: [Session], unit: WeightUnit, now: Millis, words: DayWords) -> Item? {
        let history: [(session: Session, sets: [SetLog])] = sessions.compactMap { s in
            // A cardio set can be a distance without a time.
            let sets = s.exercises.filter { $0.exerciseId == ex.id }.flatMap(\.sets)
                .filter { Coach.isHardSet($0) && ($0.reps >= 1 || (ex.isCardio && ($0.distanceM ?? 0) > 0)) }
            return sets.isEmpty ? nil : (s, sets)
        }
        let metric: Metric
        if ex.isCardio { metric = history.contains { $0.sets.contains { $0.reps >= 1 } } || history.isEmpty ? .cardio : .distance }
        else if ex.measure == .seconds { metric = .time }
        else if ex.measure != .reps { return nil }
        else if Coach.isAssisted(ex) { metric = .assistance }
        else if ex.loading == .bodyweight || !history.contains(where: { $0.sets.contains { $0.weightKg > 0 } }) { metric = .reps }
        else { metric = .estimate }

        let far = Cardio.distanceUnit(ex, unit)
        let points: [Point] = history.compactMap { entry in
            guard let set = best(entry.sets, metric) else { return nil }
            let value: Double = switch metric {
            case .estimate: rounded(Coach.e1rm(weightKg: set.weightKg, reps: set.reps) ?? 0, unit)
            case .reps, .time: Double(set.reps)
            case .assistance: fromKg(set.weightKg, unit)
            // Two decimals of a minute still give back the exact seconds.
            case .cardio: jsRound(Double(set.reps) / 60 * 100) / 100
            case .distance: Cardio.fromMeters(set.distanceM ?? 0, far)
            }
            return Point(id: entry.session.id, at: entry.session.startedAt, value: value, weightKg: set.weightKg,
                         setText: ex.isCardio ? Cardio.setText(seconds: set.reps, meters: set.distanceM, ex, unit, pace: true)
                             : WorkoutShareCard.setText(set.weightKg, set.reps, ex, unit),
                         day: words.day(entry.session.startedAt, now: now))
        }
        let names: (String, String) = switch metric {
        case .estimate: (ex.loading == .perHand ? "Estimated 1-rep max per dumbbell" : "Estimated 1-rep max", unit.rawValue)
        case .reps: ("Most reps in a set", "reps")
        case .time: ("Longest set", "seconds")
        case .assistance: ("Least assistance", unit.rawValue)
        case .cardio: ("Longest time", "minutes")
        case .distance: ("Longest distance", far.rawValue)
        }
        return Item(id: ex.id, name: ex.name, metric: metric, measureName: names.0, unitName: names.1,
                    points: points, sentences: sentences(points, metric, unit: unit, far: far, bodyweight: ex.loading == .bodyweight))
    }

    private static func best(_ sets: [SetLog], _ metric: Metric) -> SetLog? {
        switch metric {
        case .estimate:
            // Reps past 12 do not raise the estimate, so they settle ties.
            sets.filter { $0.weightKg > 0 }.max {
                (Coach.e1rm(weightKg: $0.weightKg, reps: $0.reps) ?? 0, $0.reps) < (Coach.e1rm(weightKg: $1.weightKg, reps: $1.reps) ?? 0, $1.reps)
            }
        case .reps, .time: sets.max { ($0.reps, $0.weightKg) < ($1.reps, $1.weightKg) }
        case .assistance: sets.min { ($0.weightKg, -$0.reps) < ($1.weightKg, -$1.reps) }
        case .cardio: sets.filter { $0.reps >= 1 }.max { ($0.reps, $0.distanceM ?? 0) < ($1.reps, $1.distanceM ?? 0) }
        case .distance: sets.max { ($0.distanceM ?? 0) < ($1.distanceM ?? 0) }
        }
    }

    /// Estimates are not precise enough for decimals in lb.
    static func rounded(_ kg: Double, _ unit: WeightUnit) -> Double {
        let v = fromKg(kg, unit)
        return unit == .lb ? v.rounded() : (v * 2).rounded() / 2
    }

    private static func sentences(_ points: [Point], _ metric: Metric, unit: WeightUnit, far: DistanceUnit, bodyweight: Bool) -> [String] {
        guard let a = points.first, let b = points.last else { return ["Not logged in this routine yet."] }
        if points.count == 1 { return ["Done once, on \(a.day): \(a.setText). Do it again to see a change."] }
        let d = b.value - a.value, way = d > 0 ? "Up" : "Down", size = numText(abs(d))
        let from = numText(a.value), to = numText(b.value), u = unit.rawValue
        var out: [String] = []
        switch metric {
        case .estimate:
            out.append(abs(d) < (unit == .lb ? 5 : 2.5)
                ? "About the same since \(a.day): estimated 1-rep max \(from) \(u) then, \(to) \(u) at the latest workout."
                : "\(way) about \(size) \(u) since \(a.day), from \(from) to \(to) \(u) estimated 1-rep max.")
        case .reps:
            out.append(d == 0
                ? "Same since \(a.day): your best set was \(plural(Int(a.value), "rep")) then and at the latest workout."
                : "\(way) \(plural(Int(abs(d)), "rep")) since \(a.day): your best set went from \(from) to \(plural(Int(b.value), "rep")).")
        case .time:
            out.append(d == 0
                ? "Same since \(a.day): your longest set was \(plural(Int(a.value), "second")) then and at the latest workout."
                : "\(way) \(plural(Int(abs(d)), "second")) since \(a.day): your longest set went from \(from) to \(plural(Int(b.value), "second")).")
        case .assistance:
            out.append(abs(d) < 0.01
                ? "Same assistance since \(a.day): \(from) \(u)."
                : "\(way) \(size) \(u) of assistance since \(a.day), from \(from) to \(to) \(u).")
        case .cardio:
            func clock(_ minutes: Double) -> String { clockText(minutes * 60) }
            out.append(d == 0
                ? "Same since \(a.day): your longest time was \(clock(a.value)) then and at the latest workout."
                : "\(way) \(clock(abs(d))) since \(a.day): your longest time went from \(clock(a.value)) to \(clock(b.value)).")
        case .distance:
            out.append(abs(d) < 0.01
                ? "Same since \(a.day): your longest distance was \(from) \(far.rawValue) then and at the latest workout."
                : "\(way) \(size) \(far.rawValue) since \(a.day): your longest distance went from \(from) to \(to) \(far.rawValue).")
        }
        out.append("First: \(a.setText). Latest, on \(b.day): \(b.setText).")
        if (metric == .reps || metric == .time) && abs(a.weightKg - b.weightKg) > 0.01 {
            out.append("The \(bodyweight ? "added weight" : "weight") changed too, so compare the whole set.")
        }
        // The first and latest workouts alone can hide a better one in between.
        let sign: Double = metric == .assistance ? -1 : 1
        if let top = points.max(by: { $0.value * sign < $1.value * sign }), top.value * sign > max(a.value * sign, b.value * sign) {
            out.append("Your \(metric == .cardio || metric == .distance ? "longest" : "best") was on \(top.day): \(top.setText).")
        }
        return out
    }
}

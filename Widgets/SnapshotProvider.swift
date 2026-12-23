import Foundation
import PlatewiseKit
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    /// nil: the app has not shared anything yet, or the App Group is not set up.
    let snapshot: WidgetSnapshot?
}

/// Only reads. The app reloads the timelines when the data changes; the midnight entries move the day marks and the week.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: Date(), snapshot: sample()) }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (SnapshotEntry) -> Void) {
        let saved = read()
        completion(SnapshotEntry(date: Date(), snapshot: saved ?? (context.isPreview ? sample() : nil)))
    }
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<SnapshotEntry>) -> Void) {
        let saved = read()
        let entries: [SnapshotEntry] = WidgetSnapshot.timelineDates(from: Date()).map { SnapshotEntry(date: $0, snapshot: saved) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
    private func read() -> WidgetSnapshot? { SharedContainer.url.flatMap { WidgetSnapshot.read(from: $0) } }
    /// For the widget gallery.
    private func sample() -> WidgetSnapshot {
        let next = WidgetSnapshot.Next(routineId: "sample", dayId: "sample", title: "Full body", routineName: "Full body",
                                       exercises: ["Back squat", "Bench press", "Barbell row", "Plank"], minutes: 45)
        return WidgetSnapshot(ready: true, next: next, weeklyGoal: 3, workouts: [Date().ms])
    }
}

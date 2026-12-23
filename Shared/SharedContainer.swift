import Foundation

/// The App Group folder the app and the widgets both see. The id is set in project.yml and reaches the code through Info.plist.
enum SharedContainer {
    /// nil when the App Group is not set up; everything must keep working without it.
    static var url: URL? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "PlatewiseAppGroup") as? String, !id.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
}

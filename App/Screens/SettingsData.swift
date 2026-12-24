import SwiftUI
import UniformTypeIdentifiers
import PlatewiseKit

/// A file made in memory, for the save dialog.
struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct SettingsData: View {
    @Environment(AppModel.self) private var model
    @State private var file: ExportFile?
    @State private var isBackup = true
    @State private var exporting = false

    var body: some View {
        Section {
            Button("Back Up to a File") { export(backup: true) }
                .fileExporter(isPresented: $exporting, document: file, contentType: isBackup ? UTType.json : UTType.commaSeparatedText, defaultFilename: filename, onCompletion: finished)
            SettingsRestore()
            SettingsImport()
            Button("Export Sets as CSV") { export(backup: false) }
        } header: {
            Text("Your data")
        } footer: {
            Text("\(lastBackup) A backup holds everything and can be restored on any device.")
        }
    }

    private var lastBackup: String {
        guard let at = model.profile?.lastBackupAt else { return "You haven’t backed up yet." }
        return "Last backup \(at.date.formatted(date: .abbreviated, time: .omitted))."
    }

    private var filename: String {
        let day = Date().formatted(.iso8601.year().month().day())
        return isBackup ? "platewise-backup-\(day).json" : "platewise-sets-\(day).csv"
    }

    private func export(backup: Bool) {
        isBackup = backup
        do {
            file = ExportFile(data: backup ? try model.exportBackup() : model.exportCSV())
            exporting = true
        } catch {
            model.saveError = "The backup could not be made. Your data is unchanged."
        }
    }

    private func finished(_ result: Result<URL, Error>) {
        if case .success = result, isBackup {
            model.updateProfile { $0.lastBackupAt = nowMs() }
        }
    }
}

/// Pick a Strong or Hevy export, look it over, add it.
private struct SettingsImport: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var reading = false
    @State private var source: ImportSource?
    @State private var last: WorkoutImport.Receipt?
    @State private var problem: String?

    var body: some View {
        Button { picking = true } label: {
            HStack {
                Text("Import From Strong or Hevy")
                if reading {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(reading)
        .fileImporter(isPresented: $picking, allowedContentTypes: [UTType.commaSeparatedText, UTType.plainText], onCompletion: read)
        .sheet(item: $source) { chosen in
            ImportView(source: chosen) { last = $0 }
        }
        .alert("Not imported", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK") { problem = nil }
        } message: {
            Text(problem ?? "")
        }
        if let added = last, !added.sessionIds.isEmpty {
            Button("Undo last import (\(plural(added.sessionIds.count, "workout")))") {
                model.undoImport(added)
                last = nil
            }
        }
    }

    private func read(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            problem = "That file couldn’t be read. Nothing was changed."
            return
        }
        let options = WorkoutImport.Options(unit: model.unit)
        reading = true
        Task {
            do {
                let parsed = try await readImport(data, options)
                source = ImportSource(data: data, options: options, parsed: parsed)
            } catch {
                problem = error.localizedDescription
            }
            reading = false
        }
    }
}

/// Pick a file, confirm, replace everything.
private struct SettingsRestore: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var data: Data?
    @State private var name = ""
    @State private var confirming = false
    @State private var message: String?

    var body: some View {
        Button("Restore From a File") { picking = true }
            .fileImporter(isPresented: $picking, allowedContentTypes: [UTType.json], onCompletion: read)
            .alert("Replace everything?", isPresented: $confirming) {
                Button("Replace with backup", role: .destructive, action: restore)
                Button("Cancel", role: .cancel) { data = nil }
            } message: {
                Text("Restoring \(name) removes what’s on this device now and puts the backup in its place.")
            }
            .background {
                Color.clear.alert("Restore", isPresented: hasMessage) {
                    Button("OK") { message = nil }
                } message: {
                    Text(message ?? "")
                }
            }
    }

    private var hasMessage: Binding<Bool> {
        Binding(get: { message != nil }, set: { if !$0 { message = nil } })
    }

    private func read(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            data = try Data(contentsOf: url)
            name = url.lastPathComponent
            confirming = true
        } catch {
            message = "That file couldn’t be read. Nothing was changed."
        }
    }

    private func restore() {
        guard let chosen = data else { return }
        data = nil
        let text: String
        do {
            text = try model.importBackup(chosen)
        } catch let error as BackupProblem {
            text = error.message
        } catch {
            text = "That file couldn’t be restored."
        }
        // Let the confirmation close before showing the result.
        Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            message = text
        }
    }
}

struct SettingsDelete: View {
    @Environment(AppModel.self) private var model
    @State private var first = false
    @State private var second = false

    var body: some View {
        Section {
            Button("Delete Everything", role: .destructive) { first = true }
                .alert("Delete everything?", isPresented: $first) {
                    Button("Continue", role: .destructive, action: askAgain)
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("All workouts, routines and settings on this device will be removed. Back up first if you might want them again.")
                }
                .background {
                    Color.clear.alert("Are you sure?", isPresented: $second) {
                        Button("Delete everything now", role: .destructive) { model.deleteEverything() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This can’t be undone.")
                    }
                }
        } footer: {
            Text("Removes your profile, routines, workouts, body measurements and custom exercises from this iPhone, and from your Apple Watch the next time it connects. Copies in Apple Health stay.")
        }
    }

    private func askAgain() {
        Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            second = true
        }
    }
}

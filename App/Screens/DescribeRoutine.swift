import SwiftUI
import PlatewiseKit
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device model drafts a routine as text. It only exists on iOS 26 with Apple Intelligence.
enum RoutineDrafter {
    /// nil when it can draft; otherwise a plain sentence saying why not.
    static var problem: String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return nil
            case .unavailable(.deviceNotEligible): return "This iPhone does not support Apple Intelligence, so it can't draft a routine from a description."
            case .unavailable(.appleIntelligenceNotEnabled): return "To describe a routine, turn on Apple Intelligence in the iPhone's Settings."
            case .unavailable(.modelNotReady): return "Apple Intelligence is still getting ready. Try describing a routine later."
            default: return "Describing a routine is not available on this iPhone right now."
            }
        }
        #endif
        return "Describing a routine needs iOS 26 and Apple Intelligence."
    }

    static func draft(_ request: String, instructions: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let session = LanguageModelSession(instructions: instructions)
            return try await session.respond(to: request).content
        }
        #endif
        throw CancellationError()
    }
}

/// The "Describe it" box. The draft goes to the same preview as typed text.
struct DescribeRoutineSection: View {
    let onDraft: (ParsedRoutine) -> Void

    @Environment(AppModel.self) private var model
    @State private var request = ""
    @State private var working = false
    @State private var message: String?

    var body: some View {
        if let problem = RoutineDrafter.problem {
            Section { Text(problem).font(.footnote).foregroundStyle(.secondary) }
        } else {
            Section {
                TextField("Three days, dumbbells, 45 minutes", text: $request, axis: .vertical)
                    .lineLimit(2...5)
                    .accessibilityLabel("Describe the routine you want")
                Button(working ? "Drafting" : "Draft it") { Task { await run() } }
                    .frame(minHeight: 44)
                    .disabled(working || request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let message { Text(message).font(.subheadline) }
            } header: {
                Text("Describe it")
            } footer: {
                Text("Written on your iPhone by Apple Intelligence. Check it before you use it. It never sets weights.")
            }
        }
    }

    private func run() async {
        message = nil
        if RoutineDraft.isMedical(request) { message = RoutineDraft.refusal; return }
        working = true
        defer { working = false }
        let library = model.library
        let owned = model.profile?.equipment
        do {
            let reply = try await RoutineDrafter.draft(String(request.prefix(500)), instructions: RoutineDraft.instructions(library, owned: owned))
            let drafted = RoutineDraft.read(reply, library: library, owned: owned)
            if drafted.exercises.isEmpty {
                message = "No routine came back. Try saying how many days and what equipment you have."
            } else {
                onDraft(drafted)
            }
        } catch {
            message = "That did not work. Try again, or type the routine instead."
        }
    }
}

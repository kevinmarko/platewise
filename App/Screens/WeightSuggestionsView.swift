import SwiftUI
import PlatewiseKit

/// Explains the written rules behind suggested weights and reps.
struct WeightSuggestionsView: View {
    @Environment(AppModel.self) private var model

    private static let acsm = "American College of Sports Medicine position stand on resistance training, 2026"

    private struct Lesson: Identifiable {
        var id: String { title }
        let title: String
        let text: [String]
    }

    private static let lessons: [Lesson] = [
        Lesson(title: "Double progression: reps first, then weight", text: [
            "Each exercise has a rep range, such as 8 to 12. You keep the same weight and try to add a rep to each set from one workout to the next.",
            "When every working set reaches the top of the range with effort to spare, the weight goes up by the smallest sensible step and the reps return to the bottom of the range.",
            "If you fall a little short, the weight holds. If you fall far short on the first set, it drops straight away. A third tough workout in a row also takes some weight off, and weight never goes up after you flag pain.",
            "Weight goes up by no more than 10% at a time. When the next plate or dumbbell is a bigger jump than that, you add a few extra reps first.",
            "These progression rules are common practice.",
        ]),
        Lesson(title: "Reps in reserve: how hard a set should be", text: [
            "Reps in reserve means how many more good reps you could have done when you stopped. If you stop at 8 and could have done 10, that is 2 in reserve.",
            "The \(acsm), found that training to failure did not consistently change results for average healthy adults. So you can usually stop about 2 or 3 reps short.",
            "If your rating and your actual reps disagree, the suggestion goes by the reps.",
        ]),
        Lesson(title: "Weekly sets and how often", text: [
            "The \(acsm), recommends training every major muscle group at least twice a week.",
            "For muscle growth it points to about 10 hard sets per muscle each week. For strength it points to loads around 80% of your one-rep max or more, for 2 to 3 sets per exercise.",
            "A hard set is a working set, not a warm-up. A muscle that helps with a lift but is not its main target counts as half a set. Ready-made routines stop at 20 direct weekly sets per muscle.",
        ]),
        Lesson(title: "Lighter weeks", text: [
            "Platewise may suggest a lighter week after several weeks of steady training, when two or more big lifts stall together, when the same weight starts feeling much harder, or when you report being worn out twice in a week.",
            "You do the same exercises with about half the sets, about 10% less weight and at least 4 reps in reserve. It is always a suggestion. You can say not now, or turn it off in settings.",
            "Lighter week rules are common practice, not a finding of the position stand.",
        ]),
        Lesson(title: "Rest and warm-ups", text: [
            "Heavy lifts that use several joints usually get about 2.5 to 3 minutes of rest. Smaller single-joint exercises get about 1 to 1.5 minutes. You can set your own in each routine.",
            "Before heavy barbell or machine lifts, you work up with a few easier sets at roughly 40%, 60% and 80% of your working weight, with fewer reps each time.",
            "Rest and warm-up rules are common practice.",
        ]),
        Lesson(title: "Estimated one-rep max", text: [
            "This is a guess at the most you could lift once, worked out from a lighter set with the Epley formula: weight × (1 + reps ÷ 30).",
            "It gets less reliable as reps go up, so sets are counted at no more than 12 reps. Use it to see your trend, not as a weight to go and try.",
        ]),
    ]

    private var suggest: Binding<Bool> {
        Binding(get: { model.profile?.suggestWeights != false }, set: { new in model.updateProfile { $0.suggestWeights = new } })
    }

    var body: some View {
        List {
            Group {
                Section {
                    Toggle("Suggest my next weight", isOn: suggest)
                } header: {
                    Text("Platewise reads your log and fills in the next weight and reps. You can always change them.")
                        .textCase(nil)
                } footer: {
                    Text("Off: every set starts from what you did last time.")
                }
                Section("How It Works") {
                    ForEach(Self.lessons) { (lesson: Lesson) in row(lesson) }
                }
                Section {
                    if let url = URL(string: "https://doi.org/10.1249/MSS.0000000000003897") {
                        Link("DOI 10.1249/MSS.0000000000003897", destination: url)
                    }
                } header: {
                    Text("Source")
                } footer: {
                    Text("\(Self.acsm). These are written rules, not medical advice. If something hurts, stop and see a professional.")
                }
            }
            .listRowBackground(Theme.card)
        }
        .appScreen()
        .navigationTitle("Weight Suggestions")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ lesson: Lesson) -> some View {
        DisclosureGroup(lesson.title) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(lesson.text, id: \.self) { (paragraph: String) in Text(paragraph) }
            }
            .padding(.vertical, 4)
        }
    }
}

import Foundation
import AppIntents

extension Button {
    public init<I: AppIntent>(intent: I, @ViewBuilder label: () -> Label) { fatalError() }
    public init<I: AppIntent>(role: ButtonRole?, intent: I, @ViewBuilder label: () -> Label) { fatalError() }
}
extension Button where Label == Text {
    public init<I: AppIntent>(_ titleKey: LocalizedStringKey, intent: I) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol, I: AppIntent>(_ title: S, intent: I) { fatalError() }
    public init<I: AppIntent>(_ titleKey: LocalizedStringKey, role: ButtonRole?, intent: I) { fatalError() }
}
extension Toggle {
    public init<I: AppIntent>(isOn: Bool, intent: I, @ViewBuilder label: () -> Label) { fatalError() }
}

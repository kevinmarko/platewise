@_exported import Foundation
@_exported import Observation
@_exported import CoreGraphics
@_exported import UIKit
import UniformTypeIdentifiers

// ---- View ----
@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get }
}
extension Never: View { public typealias Body = Never; public var body: Never { fatalError() } }
extension View where Body == Never { public var body: Never { fatalError() } }

/// Result of every stubbed modifier.
public struct _M: View { public typealias Body = Never; public init() { fatalError() } }

public struct EmptyView: View { public typealias Body = Never; nonisolated public init() {} }
public struct TupleView<T>: View { public typealias Body = Never; public var value: T; nonisolated public init(_ value: T) { fatalError() } }
public struct _ConditionalContent<TrueContent, FalseContent>: View { public typealias Body = Never }
public struct AnyView: View {
    public typealias Body = Never
    nonisolated public init<V: View>(_ view: V) { fatalError() }
    nonisolated public init<V: View>(erasing view: V) { fatalError() }
}
extension Optional: View where Wrapped: View { public typealias Body = Never; public var body: Never { fatalError() } }

@resultBuilder public struct ViewBuilder {
    public static func buildBlock() -> EmptyView { fatalError() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<(repeat each Content)> { fatalError() }
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildIf<Content: View>(_ content: Content?) -> Content? { content }
    public static func buildEither<T: View, F: View>(first: T) -> _ConditionalContent<T, F> { fatalError() }
    public static func buildEither<T: View, F: View>(second: F) -> _ConditionalContent<T, F> { fatalError() }
    public static func buildLimitedAvailability<Content: View>(_ content: Content) -> AnyView { fatalError() }
}

@MainActor @preconcurrency public protocol ViewModifier {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func body(content: Self.Content) -> Self.Body
    typealias Content = _ViewModifier_Content<Self>
}
public struct _ViewModifier_Content<Modifier: ViewModifier>: View { public typealias Body = Never }
public struct ModifiedContent<Content, Modifier> {
    public var content: Content; public var modifier: Modifier
    public init(content: Content, modifier: Modifier) { fatalError() }
}
extension ModifiedContent: View where Content: View, Modifier: ViewModifier { public typealias Body = Never }
extension View {
    public func modifier<T: ViewModifier>(_ modifier: T) -> ModifiedContent<Self, T> { fatalError() }
}
public struct EmptyModifier: ViewModifier { public func body(content: Content) -> Content { content }; public static var identity: EmptyModifier { fatalError() } }

// ---- App / Scene ----
@MainActor @preconcurrency public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder @MainActor @preconcurrency var body: Self.Body { get }
}
extension Never: Scene {}
public struct _S: Scene { public typealias Body = Never; public var body: Never { fatalError() } }
@resultBuilder public struct SceneBuilder {
    public static func buildExpression<Content: Scene>(_ content: Content) -> Content { content }
    public static func buildBlock<Content: Scene>(_ content: Content) -> Content { content }
    public static func buildBlock<C0: Scene, C1: Scene>(_ c0: C0, _ c1: C1) -> _S { fatalError() }
    public static func buildBlock<C0: Scene, C1: Scene, C2: Scene>(_ c0: C0, _ c1: C1, _ c2: C2) -> _S { fatalError() }
    public static func buildOptional(_ content: (any Scene & Sendable)?) -> _S { fatalError() }
}
@MainActor @preconcurrency public protocol App {
    associatedtype Body: Scene
    @SceneBuilder @MainActor @preconcurrency var body: Self.Body { get }
    @MainActor @preconcurrency init()
}
extension App { @MainActor public static func main() { fatalError() } }
public struct WindowGroup<Content: View>: Scene {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init(@ViewBuilder content: @escaping () -> Content) { fatalError() }
    nonisolated public init(id: String, @ViewBuilder content: @escaping () -> Content) { fatalError() }
}
public struct BackgroundTask<Request, Response>: Sendable {
    public static func appRefresh(_ identifier: String) -> BackgroundTask<Void, Void> { fatalError() }
    #if WATCH_STUB
    public static var watchConnectivity: BackgroundTask<Void, Void> { fatalError() }
    #endif
}
extension Scene {
    nonisolated public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void) -> _S { fatalError() }
    nonisolated public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> _S { fatalError() }
    nonisolated public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> _S { fatalError() }
    nonisolated public func environment<T: AnyObject & Observable>(_ object: T?) -> _S { fatalError() }
    nonisolated public func backgroundTask<D, R>(_ task: BackgroundTask<D, R>, action: @escaping @Sendable (D) async -> R) -> _S { fatalError() }
}
#if !WATCH_STUB
@MainActor @propertyWrapper public struct UIApplicationDelegateAdaptor<DelegateType: NSObject & UIApplicationDelegate>: DynamicProperty {
    public var wrappedValue: DelegateType { fatalError() }
    public init(_ delegateType: DelegateType.Type = DelegateType.self) { fatalError() }
}
public protocol UIViewControllerRepresentable: View where Body == Never {
    associatedtype UIViewControllerType: UIViewController
    associatedtype Coordinator = Void
    @MainActor func makeUIViewController(context: Context) -> UIViewControllerType
    @MainActor func updateUIViewController(_ uiViewController: UIViewControllerType, context: Context)
    @MainActor func makeCoordinator() -> Coordinator
    typealias Context = UIViewControllerRepresentableContext<Self>
}
public struct UIViewControllerRepresentableContext<R: UIViewControllerRepresentable> { public var coordinator: R.Coordinator { fatalError() } }
extension UIViewControllerRepresentable where Coordinator == Void { public func makeCoordinator() {} }
#endif

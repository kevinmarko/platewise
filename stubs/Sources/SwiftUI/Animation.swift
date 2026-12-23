import Foundation

public struct Animation: Equatable, Sendable {
    public static var `default`: Animation { fatalError() }
    public static var linear: Animation { fatalError() }
    public static var easeIn: Animation { fatalError() }
    public static var easeOut: Animation { fatalError() }
    public static var easeInOut: Animation { fatalError() }
    public static func linear(duration: TimeInterval) -> Animation { fatalError() }
    public static func easeIn(duration: TimeInterval) -> Animation { fatalError() }
    public static func easeOut(duration: TimeInterval) -> Animation { fatalError() }
    public static func easeInOut(duration: TimeInterval) -> Animation { fatalError() }
    public static var spring: Animation { fatalError() }
    public static var bouncy: Animation { fatalError() }
    public static var smooth: Animation { fatalError() }
    public static var snappy: Animation { fatalError() }
    public static var interactiveSpring: Animation { fatalError() }
    public static func spring(response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: TimeInterval = 0) -> Animation { fatalError() }
    public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0.0, blendDuration: Double = 0) -> Animation { fatalError() }
    public static func interactiveSpring(response: Double = 0.15, dampingFraction: Double = 0.86, blendDuration: TimeInterval = 0.25) -> Animation { fatalError() }
    public static func interpolatingSpring(stiffness: Double, damping: Double) -> Animation { fatalError() }
    public static func bouncy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { fatalError() }
    public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { fatalError() }
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { fatalError() }
    public func delay(_ delay: TimeInterval) -> Animation { fatalError() }
    public func speed(_ speed: Double) -> Animation { fatalError() }
    public func repeatCount(_ repeatCount: Int, autoreverses: Bool = true) -> Animation { fatalError() }
    public func repeatForever(autoreverses: Bool = true) -> Animation { fatalError() }
}
public struct AnimationCompletionCriteria: Hashable, Sendable { public static var logicallyComplete: Self { fatalError() }; public static var removed: Self { fatalError() } }
public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result { fatalError() }
public func withAnimation<Result>(_ animation: Animation? = .default, completionCriteria: AnimationCompletionCriteria = .logicallyComplete, _ body: () throws -> Result, completion: @escaping () -> Void) rethrows -> Result { fatalError() }
public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows -> Result { fatalError() }

public struct AnyTransition: Sendable {
    public static var identity: AnyTransition { fatalError() }
    public static var opacity: AnyTransition { fatalError() }
    public static var slide: AnyTransition { fatalError() }
    public static var scale: AnyTransition { fatalError() }
    public static func scale(scale: CGFloat, anchor: UnitPoint = .center) -> AnyTransition { fatalError() }
    public static func move(edge: Edge) -> AnyTransition { fatalError() }
    public static func push(from edge: Edge) -> AnyTransition { fatalError() }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { fatalError() }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { fatalError() }
    public func combined(with other: AnyTransition) -> AnyTransition { fatalError() }
    public func animation(_ animation: Animation?) -> AnyTransition { fatalError() }
}
public struct ContentTransition: Equatable, Sendable {
    public static var identity: ContentTransition { fatalError() }
    public static var opacity: ContentTransition { fatalError() }
    public static var interpolate: ContentTransition { fatalError() }
    public static func numericText(countsDown: Bool = false) -> ContentTransition { fatalError() }
    public static func numericText(value: Double) -> ContentTransition { fatalError() }
    public static func symbolEffect<T: ContentTransitionSymbolEffect & SymbolEffect>(_ effect: T, options: SymbolEffectOptions = .default) -> ContentTransition { fatalError() }
    public static var symbolEffect: ContentTransition { fatalError() }
}
// Symbols framework
public protocol SymbolEffect: Sendable {}
public protocol IndefiniteSymbolEffect {}
public protocol DiscreteSymbolEffect {}
public protocol ContentTransitionSymbolEffect {}
public struct SymbolEffectOptions: Sendable {
    public static var `default`: SymbolEffectOptions { fatalError() }
    public static var repeating: SymbolEffectOptions { fatalError() }
    public static var nonRepeating: SymbolEffectOptions { fatalError() }
    public static func `repeat`(_ count: Int) -> SymbolEffectOptions { fatalError() }
    public static func speed(_ speed: Double) -> SymbolEffectOptions { fatalError() }
}
public struct BounceSymbolEffect: SymbolEffect, DiscreteSymbolEffect { public var up: Self { fatalError() }; public var down: Self { fatalError() } }
public struct PulseSymbolEffect: SymbolEffect, DiscreteSymbolEffect, IndefiniteSymbolEffect {}
public struct VariableColorSymbolEffect: SymbolEffect, DiscreteSymbolEffect, IndefiniteSymbolEffect { public var iterative: Self { fatalError() }; public var reversing: Self { fatalError() }; public var cumulative: Self { fatalError() } }
public struct ScaleSymbolEffect: SymbolEffect, IndefiniteSymbolEffect { public var up: Self { fatalError() }; public var down: Self { fatalError() } }
public struct AppearSymbolEffect: SymbolEffect, IndefiniteSymbolEffect {}
public struct DisappearSymbolEffect: SymbolEffect, IndefiniteSymbolEffect {}
public struct ReplaceSymbolEffect: SymbolEffect, ContentTransitionSymbolEffect { public var downUp: Self { fatalError() }; public var upUp: Self { fatalError() }; public var offUp: Self { fatalError() } }
public struct AutomaticSymbolEffect: SymbolEffect, ContentTransitionSymbolEffect {}
extension SymbolEffect where Self == BounceSymbolEffect { public static var bounce: BounceSymbolEffect { fatalError() } }
extension SymbolEffect where Self == PulseSymbolEffect { public static var pulse: PulseSymbolEffect { fatalError() } }
extension SymbolEffect where Self == VariableColorSymbolEffect { public static var variableColor: VariableColorSymbolEffect { fatalError() } }
extension SymbolEffect where Self == ScaleSymbolEffect { public static var scale: ScaleSymbolEffect { fatalError() } }
extension SymbolEffect where Self == AppearSymbolEffect { public static var appear: AppearSymbolEffect { fatalError() } }
extension SymbolEffect where Self == DisappearSymbolEffect { public static var disappear: DisappearSymbolEffect { fatalError() } }
extension SymbolEffect where Self == ReplaceSymbolEffect { public static var replace: ReplaceSymbolEffect { fatalError() } }
extension SymbolEffect where Self == AutomaticSymbolEffect { public static var automatic: AutomaticSymbolEffect { fatalError() } }

public struct SensoryFeedback: Equatable, Sendable {
    public static var success: SensoryFeedback { fatalError() }
    public static var warning: SensoryFeedback { fatalError() }
    public static var error: SensoryFeedback { fatalError() }
    public static var selection: SensoryFeedback { fatalError() }
    public static var increase: SensoryFeedback { fatalError() }
    public static var decrease: SensoryFeedback { fatalError() }
    public static var start: SensoryFeedback { fatalError() }
    public static var stop: SensoryFeedback { fatalError() }
    public static var alignment: SensoryFeedback { fatalError() }
    public static var levelChange: SensoryFeedback { fatalError() }
    public static var impact: SensoryFeedback { fatalError() }
    public struct Weight: Equatable, Sendable { public static var light: Weight { fatalError() }; public static var medium: Weight { fatalError() }; public static var heavy: Weight { fatalError() } }
    public struct Flexibility: Equatable, Sendable { public static var rigid: Flexibility { fatalError() }; public static var solid: Flexibility { fatalError() }; public static var soft: Flexibility { fatalError() } }
    public static func impact(weight: Weight = .medium, intensity: Double = 1.0) -> SensoryFeedback { fatalError() }
    public static func impact(flexibility: Flexibility, intensity: Double = 1.0) -> SensoryFeedback { fatalError() }
}

// ---- Gestures ----
@MainActor @preconcurrency public protocol Gesture<Value> { associatedtype Value; associatedtype Body: Gesture; var body: Self.Body { get } }
extension Never: Gesture { public typealias Value = Never }
public struct _G<Value>: Gesture { public typealias Body = Never; public var body: Never { fatalError() } }
extension Gesture {
    public func onEnded(_ action: @escaping (Value) -> Void) -> _G<Value> { fatalError() }
    public func onChanged(_ action: @escaping (Value) -> Void) -> _G<Value> where Value: Equatable { fatalError() }
    public func updating<State>(_ state: GestureState<State>, body: @escaping (Value, inout State, inout Transaction) -> Void) -> _G<Value> { fatalError() }
    public func simultaneously<Other: Gesture>(with other: Other) -> _G<Value> { fatalError() }
    public func sequenced<Other: Gesture>(before other: Other) -> _G<Value> { fatalError() }
    public func exclusively<Other: Gesture>(before other: Other) -> _G<Value> { fatalError() }
}
public struct TapGesture: Gesture { public typealias Value = Void; public typealias Body = Never; public var body: Never { fatalError() }; nonisolated public init(count: Int = 1) {} }
public struct SpatialTapGesture: Gesture { public struct Value: Equatable, Sendable { public var location: CGPoint }; public typealias Body = Never; public var body: Never { fatalError() }; nonisolated public init(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local) {} }
public struct LongPressGesture: Gesture { public typealias Value = Bool; public typealias Body = Never; public var body: Never { fatalError() }; nonisolated public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) {} }
public struct DragGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public var time: Date, location: CGPoint, startLocation: CGPoint, translation: CGSize, predictedEndLocation: CGPoint, predictedEndTranslation: CGSize, velocity: CGSize
    }
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local) {}
}
#if !WATCH_STUB
public struct MagnifyGesture: Gesture {
    public struct Value: Equatable, Sendable { public var magnification: CGFloat }
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init(minimumScaleDelta: CGFloat = 0.01) {}
}
#endif
public struct GestureMask: OptionSet, Sendable { public var rawValue: UInt32; public init(rawValue: UInt32) { fatalError() }; public static var all: GestureMask { fatalError() }; public static var none: GestureMask { fatalError() }; public static var gesture: GestureMask { fatalError() }; public static var subviews: GestureMask { fatalError() } }

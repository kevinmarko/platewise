import Foundation

public protocol VectorArithmetic: AdditiveArithmetic { mutating func scale(by rhs: Double); var magnitudeSquared: Double { get } }
extension Double: VectorArithmetic { public mutating func scale(by rhs: Double) {}; public var magnitudeSquared: Double { fatalError() } }
extension CGFloat: VectorArithmetic { public mutating func scale(by rhs: Double) {}; public var magnitudeSquared: Double { fatalError() } }
public struct EmptyAnimatableData: VectorArithmetic { public static var zero: Self { fatalError() }; public static func + (l: Self, r: Self) -> Self { fatalError() }; public static func - (l: Self, r: Self) -> Self { fatalError() }; public mutating func scale(by rhs: Double) {}; public var magnitudeSquared: Double { fatalError() }; public init() {} }
public struct AnimatablePair<First: VectorArithmetic, Second: VectorArithmetic>: VectorArithmetic {
    public var first: First, second: Second
    public init(_ first: First, _ second: Second) { fatalError() }
    public static var zero: Self { fatalError() }
    public static func + (l: Self, r: Self) -> Self { fatalError() }
    public static func - (l: Self, r: Self) -> Self { fatalError() }
    public mutating func scale(by rhs: Double) {}
    public var magnitudeSquared: Double { fatalError() }
}
public protocol Animatable { associatedtype AnimatableData: VectorArithmetic; var animatableData: AnimatableData { get set } }
extension Animatable where AnimatableData == EmptyAnimatableData { public var animatableData: EmptyAnimatableData { get { fatalError() } set {} } }

public struct Path: Equatable, Sendable, Shape {
    public typealias Body = Never
    public typealias AnimatableData = EmptyAnimatableData
    public init() { fatalError() }
    public init(_ rect: CGRect) { fatalError() }
    public init(roundedRect rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous) { fatalError() }
    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { fatalError() }
    public init(ellipseIn rect: CGRect) { fatalError() }
    public init(_ callback: (inout Path) -> ()) { fatalError() }
    nonisolated public func path(in rect: CGRect) -> Path { fatalError() }
    public var isEmpty: Bool { fatalError() }
    public var boundingRect: CGRect { fatalError() }
    public func contains(_ p: CGPoint, eoFill: Bool = false) -> Bool { fatalError() }
    public mutating func move(to end: CGPoint) { fatalError() }
    public mutating func addLine(to end: CGPoint) { fatalError() }
    public mutating func addQuadCurve(to end: CGPoint, control: CGPoint) { fatalError() }
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) { fatalError() }
    public mutating func closeSubpath() { fatalError() }
    public mutating func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addRoundedRect(in rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addEllipse(in rect: CGRect, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addRects(_ rects: [CGRect], transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addLines(_ lines: [CGPoint]) { fatalError() }
    public mutating func addRelativeArc(center: CGPoint, radius: CGFloat, startAngle: Angle, delta: Angle, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addArc(tangent1End: CGPoint, tangent2End: CGPoint, radius: CGFloat, transform: CGAffineTransform = .identity) { fatalError() }
    public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) { fatalError() }
    public func trimmedPath(from: CGFloat, to: CGFloat) -> Path { fatalError() }
    public func strokedPath(_ style: StrokeStyle) -> Path { fatalError() }
    public func applying(_ transform: CGAffineTransform) -> Path { fatalError() }
    public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path { fatalError() }
}

@MainActor @preconcurrency public protocol Shape: Sendable, Animatable, View {
    nonisolated func path(in rect: CGRect) -> Path
    nonisolated func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize
}
extension Shape {
    nonisolated public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { fatalError() }
    public var body: _M { fatalError() }
}
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; nonisolated func inset(by amount: CGFloat) -> InsetShape }
public struct _Inset: InsettableShape { public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct Rectangle: InsettableShape { nonisolated public init() {}; public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct RoundedRectangle: InsettableShape {
    public var cornerSize: CGSize
    nonisolated public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) { fatalError() }
    nonisolated public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { fatalError() }
    public func path(in rect: CGRect) -> Path { fatalError() }
    public func inset(by amount: CGFloat) -> _Inset { fatalError() }
}
public struct RectangleCornerRadii: Equatable, Sendable, Animatable {
    public var topLeading: CGFloat, bottomLeading: CGFloat, bottomTrailing: CGFloat, topTrailing: CGFloat
    public init(topLeading: CGFloat = 0, bottomLeading: CGFloat = 0, bottomTrailing: CGFloat = 0, topTrailing: CGFloat = 0) { fatalError() }
}
public struct UnevenRoundedRectangle: InsettableShape {
    public var cornerRadii: RectangleCornerRadii
    nonisolated public init(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) { fatalError() }
    nonisolated public init(topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous) { fatalError() }
    public func path(in rect: CGRect) -> Path { fatalError() }
    public func inset(by amount: CGFloat) -> _Inset { fatalError() }
}
public struct Capsule: InsettableShape { nonisolated public init(style: RoundedCornerStyle = .continuous) {}; public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct Circle: InsettableShape { nonisolated public init() {}; public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct Ellipse: InsettableShape { nonisolated public init() {}; public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct ContainerRelativeShape: InsettableShape { nonisolated public init() {}; public func path(in rect: CGRect) -> Path { fatalError() }; public func inset(by amount: CGFloat) -> _Inset { fatalError() } }
public struct AnyShape: Shape { nonisolated public init<S: Shape>(_ shape: S) { fatalError() }; public func path(in rect: CGRect) -> Path { fatalError() } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { fatalError() } }
extension Shape where Self == RoundedRectangle {
    public static func rect(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) -> RoundedRectangle { fatalError() }
    public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> RoundedRectangle { fatalError() }
}
extension Shape where Self == UnevenRoundedRectangle {
    public static func rect(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) -> UnevenRoundedRectangle { fatalError() }
    public static func rect(topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous) -> UnevenRoundedRectangle { fatalError() }
}
extension Shape where Self == Capsule { public static var capsule: Capsule { fatalError() }; public static func capsule(style: RoundedCornerStyle) -> Capsule { fatalError() } }
extension Shape where Self == Circle { public static var circle: Circle { fatalError() } }
extension Shape where Self == Ellipse { public static var ellipse: Ellipse { fatalError() } }
extension Shape where Self == ContainerRelativeShape { public static var containerRelative: ContainerRelativeShape { fatalError() } }

public struct _Sh: Shape { public func path(in rect: CGRect) -> Path { fatalError() } }
extension Shape {
    public func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> _Sh { fatalError() }
    public func rotation(_ angle: Angle, anchor: UnitPoint = .center) -> _Sh { fatalError() }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> _Sh { fatalError() }
    public func offset(_ offset: CGSize) -> _Sh { fatalError() }
    public func scale(_ scale: CGFloat, anchor: UnitPoint = .center) -> _Sh { fatalError() }
    public func scale(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> _Sh { fatalError() }
    public func size(_ size: CGSize) -> _Sh { fatalError() }
    public func size(width: CGFloat, height: CGFloat) -> _Sh { fatalError() }
    public func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> _M { fatalError() }
    public func fill(style: FillStyle = FillStyle()) -> _M { fatalError() }
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> _M { fatalError() }
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> _M { fatalError() }
    public func stroke(style: StrokeStyle) -> _Sh { fatalError() }
    public func stroke(lineWidth: CGFloat = 1) -> _Sh { fatalError() }
}
extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> _M { fatalError() }
    public func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> _M { fatalError() }
    public func strokeBorder(style: StrokeStyle, antialiased: Bool = true) -> _M { fatalError() }
    public func strokeBorder(lineWidth: CGFloat = 1, antialiased: Bool = true) -> _M { fatalError() }
}

// ---- Canvas ----
public struct GraphicsContext {
    public struct Shading: Sendable {
        public static func color(_ color: Color) -> Shading { fatalError() }
        public static func color(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) -> Shading { fatalError() }
        public static var foreground: Shading { fatalError() }
        public static var background: Shading { fatalError() }
        public static func style<S: ShapeStyle>(_ style: S) -> Shading { fatalError() }
        public static func linearGradient(_ gradient: Gradient, startPoint: CGPoint, endPoint: CGPoint) -> Shading { fatalError() }
    }
    public struct ResolvedText { public func measure(in size: CGSize) -> CGSize { fatalError() }; public var shading: Shading { get { fatalError() } set {} } }
    public struct ResolvedImage { public var size: CGSize { fatalError() } }
    public var opacity: Double { get { fatalError() } set {} }
    public var blendMode: BlendMode { get { fatalError() } set {} }
    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) { fatalError() }
    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) { fatalError() }
    public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) { fatalError() }
    public func resolve(_ text: Text) -> ResolvedText { fatalError() }
    public func resolve(_ image: Image) -> ResolvedImage { fatalError() }
    public func draw(_ text: ResolvedText, at point: CGPoint, anchor: UnitPoint = .center) { fatalError() }
    public func draw(_ text: ResolvedText, in rect: CGRect) { fatalError() }
    public func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) { fatalError() }
    public func draw(_ image: ResolvedImage, at point: CGPoint, anchor: UnitPoint = .center) { fatalError() }
    public func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) { fatalError() }
    public func draw(_ image: Image, in rect: CGRect) { fatalError() }
    public mutating func translateBy(x: CGFloat, y: CGFloat) { fatalError() }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) { fatalError() }
    public mutating func rotate(by angle: Angle) { fatalError() }
    public mutating func clip(to path: Path, style: FillStyle = FillStyle()) { fatalError() }
    public func drawLayer(content: (inout GraphicsContext) throws -> Void) rethrows { fatalError() }
}
public struct Canvas<Symbols: View>: View {
    public typealias Body = Never
    public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) where Symbols == EmptyView { fatalError() }
    public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void, @ViewBuilder symbols: () -> Symbols) { fatalError() }
}

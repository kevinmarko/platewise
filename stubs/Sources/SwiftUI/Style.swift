import Foundation

// ---- Geometry values ----
public struct Angle: Hashable, Comparable, Sendable {
    public var degrees: Double; public var radians: Double
    public init() { fatalError() }
    public init(degrees: Double) { fatalError() }
    public init(radians: Double) { fatalError() }
    public static var zero: Angle { fatalError() }
    public static func degrees(_ degrees: Double) -> Angle { fatalError() }
    public static func radians(_ radians: Double) -> Angle { fatalError() }
    public static func < (lhs: Angle, rhs: Angle) -> Bool { fatalError() }
    public static func + (lhs: Angle, rhs: Angle) -> Angle { fatalError() }
    public static func - (lhs: Angle, rhs: Angle) -> Angle { fatalError() }
}
public struct UnitPoint: Hashable, Sendable {
    public var x: CGFloat, y: CGFloat
    public init() { fatalError() }
    public init(x: CGFloat, y: CGFloat) { fatalError() }
    public static var zero: UnitPoint { fatalError() }
    public static var center: UnitPoint { fatalError() }
    public static var leading: UnitPoint { fatalError() }
    public static var trailing: UnitPoint { fatalError() }
    public static var top: UnitPoint { fatalError() }
    public static var bottom: UnitPoint { fatalError() }
    public static var topLeading: UnitPoint { fatalError() }
    public static var topTrailing: UnitPoint { fatalError() }
    public static var bottomLeading: UnitPoint { fatalError() }
    public static var bottomTrailing: UnitPoint { fatalError() }
}
public enum Axis: Int8, CaseIterable, Sendable, Hashable {
    case horizontal, vertical
    public struct Set: OptionSet, Sendable {
        public var rawValue: Int8; public init(rawValue: Int8) { fatalError() }
        public static var horizontal: Axis.Set { fatalError() }
        public static var vertical: Axis.Set { fatalError() }
    }
}
public enum Edge: Int8, CaseIterable, Sendable, Hashable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable {
        public var rawValue: Int8; public init(rawValue: Int8) { fatalError() }
        public init(_ e: Edge) { fatalError() }
        public static var top: Edge.Set { fatalError() }
        public static var leading: Edge.Set { fatalError() }
        public static var bottom: Edge.Set { fatalError() }
        public static var trailing: Edge.Set { fatalError() }
        public static var all: Edge.Set { fatalError() }
        public static var horizontal: Edge.Set { fatalError() }
        public static var vertical: Edge.Set { fatalError() }
    }
}
public enum HorizontalEdge: Int8, CaseIterable, Sendable, Hashable { case leading, trailing
    public struct Set: OptionSet, Sendable { public var rawValue: Int8; public init(rawValue: Int8) { fatalError() }; public static var leading: Set { fatalError() }; public static var trailing: Set { fatalError() }; public static var all: Set { fatalError() } }
}
public enum VerticalEdge: Int8, CaseIterable, Sendable, Hashable { case top, bottom
    public struct Set: OptionSet, Sendable { public var rawValue: Int8; public init(rawValue: Int8) { fatalError() }; public init(_ e: VerticalEdge) { fatalError() }; public static var top: Set { fatalError() }; public static var bottom: Set { fatalError() }; public static var all: Set { fatalError() } }
}
public struct EdgeInsets: Equatable, Sendable {
    public var top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) { fatalError() }
    public init() { fatalError() }
}
public struct HorizontalAlignment: Equatable, Sendable {
    public static var leading: HorizontalAlignment { fatalError() }
    public static var center: HorizontalAlignment { fatalError() }
    public static var trailing: HorizontalAlignment { fatalError() }
    public static var listRowSeparatorLeading: HorizontalAlignment { fatalError() }
}
public struct VerticalAlignment: Equatable, Sendable {
    public static var top: VerticalAlignment { fatalError() }
    public static var center: VerticalAlignment { fatalError() }
    public static var bottom: VerticalAlignment { fatalError() }
    public static var firstTextBaseline: VerticalAlignment { fatalError() }
    public static var lastTextBaseline: VerticalAlignment { fatalError() }
}
public struct Alignment: Equatable, Sendable {
    public var horizontal: HorizontalAlignment, vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) { fatalError() }
    public static var center: Alignment { fatalError() }
    public static var leading: Alignment { fatalError() }
    public static var trailing: Alignment { fatalError() }
    public static var top: Alignment { fatalError() }
    public static var bottom: Alignment { fatalError() }
    public static var topLeading: Alignment { fatalError() }
    public static var topTrailing: Alignment { fatalError() }
    public static var bottomLeading: Alignment { fatalError() }
    public static var bottomTrailing: Alignment { fatalError() }
    public static var centerFirstTextBaseline: Alignment { fatalError() }
    public static var leadingFirstTextBaseline: Alignment { fatalError() }
    public static var trailingFirstTextBaseline: Alignment { fatalError() }
}
public struct ViewDimensions {
    public var width: CGFloat { fatalError() }
    public var height: CGFloat { fatalError() }
    public subscript(guide: HorizontalAlignment) -> CGFloat { fatalError() }
    public subscript(guide: VerticalAlignment) -> CGFloat { fatalError() }
}
public enum ContentMode: Hashable, CaseIterable, Sendable { case fit, fill }
public enum TextAlignment: Hashable, CaseIterable, Sendable { case leading, center, trailing }
public enum Visibility: Hashable, CaseIterable, Sendable { case automatic, visible, hidden }
public enum RoundedCornerStyle: Sendable { case circular, continuous }
public struct FillStyle: Equatable, Sendable { public init(eoFill: Bool = false, antialiased: Bool = true) { fatalError() } }
public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat; public var lineCap: CGLineCap; public var lineJoin: CGLineJoin; public var miterLimit: CGFloat; public var dash: [CGFloat]; public var dashPhase: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { fatalError() }
}
public enum BlendMode: Sendable { case normal, multiply, screen, overlay, darken, lighten, sourceAtop, destinationOver, destinationOut, plusDarker, plusLighter }

// ---- ShapeStyle ----
public protocol ShapeStyle: Sendable {}
public struct AnyShapeStyle: ShapeStyle { public init<S: ShapeStyle>(_ style: S) { fatalError() } }
extension ShapeStyle {
    public func opacity(_ opacity: Double) -> AnyShapeStyle { fatalError() }
    public func shadow(_ style: ShadowStyle) -> AnyShapeStyle { fatalError() }
}
public struct ShadowStyle: Sendable {
    public static func drop(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> ShadowStyle { fatalError() }
    public static func inner(color: Color = .black, radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> ShadowStyle { fatalError() }
}
public struct HierarchicalShapeStyle: ShapeStyle {}
extension ShapeStyle where Self == HierarchicalShapeStyle {
    public static var primary: HierarchicalShapeStyle { fatalError() }
    public static var secondary: HierarchicalShapeStyle { fatalError() }
    public static var tertiary: HierarchicalShapeStyle { fatalError() }
    public static var quaternary: HierarchicalShapeStyle { fatalError() }
    public static var quinary: HierarchicalShapeStyle { fatalError() }
}
public struct ForegroundStyle: ShapeStyle { public init() { fatalError() } }
public struct BackgroundStyle: ShapeStyle { public init() { fatalError() } }
public struct TintShapeStyle: ShapeStyle {}
public struct SelectionShapeStyle: ShapeStyle {}
public struct SeparatorShapeStyle: ShapeStyle {}
public struct FillShapeStyle: ShapeStyle {}
public struct LinkShapeStyle: ShapeStyle {}
extension ShapeStyle where Self == ForegroundStyle { public static var foreground: ForegroundStyle { fatalError() } }
extension ShapeStyle where Self == BackgroundStyle { public static var background: BackgroundStyle { fatalError() } }
extension ShapeStyle where Self == TintShapeStyle { public static var tint: TintShapeStyle { fatalError() } }
extension ShapeStyle where Self == SelectionShapeStyle { public static var selection: SelectionShapeStyle { fatalError() } }
extension ShapeStyle where Self == SeparatorShapeStyle { public static var separator: SeparatorShapeStyle { fatalError() } }
extension ShapeStyle where Self == FillShapeStyle { public static var fill: FillShapeStyle { fatalError() } }
extension ShapeStyle where Self == LinkShapeStyle { public static var link: LinkShapeStyle { fatalError() } }
public struct Material: ShapeStyle {
    public static var ultraThin: Material { fatalError() }
    public static var thin: Material { fatalError() }
    public static var regular: Material { fatalError() }
    public static var thick: Material { fatalError() }
    public static var ultraThick: Material { fatalError() }
    public static var bar: Material { fatalError() }
}
extension ShapeStyle where Self == Material {
    public static var ultraThinMaterial: Material { fatalError() }
    public static var thinMaterial: Material { fatalError() }
    public static var regularMaterial: Material { fatalError() }
    public static var thickMaterial: Material { fatalError() }
    public static var ultraThickMaterial: Material { fatalError() }
    public static var bar: Material { fatalError() }
}

public struct Color: Hashable, Sendable, ShapeStyle, View, CustomStringConvertible {
    public typealias Body = Never
    public var description: String { fatalError() }
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    public init(_ name: String, bundle: Bundle? = nil) { fatalError() }
    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) { fatalError() }
    public init(_ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) { fatalError() }
    public init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) { fatalError() }
    public init(uiColor: UIColor) { fatalError() }
    public init(_ color: UIColor) { fatalError() }
    public init(cgColor: CGColor) { fatalError() }
    public init<T: ShapeStyle>(_ style: T) where T == Color { fatalError() }
    public func opacity(_ opacity: Double) -> Color { fatalError() }
    public var gradient: AnyGradient { fatalError() }
    public static var red: Color { fatalError() }
    public static var orange: Color { fatalError() }
    public static var yellow: Color { fatalError() }
    public static var green: Color { fatalError() }
    public static var mint: Color { fatalError() }
    public static var teal: Color { fatalError() }
    public static var cyan: Color { fatalError() }
    public static var blue: Color { fatalError() }
    public static var indigo: Color { fatalError() }
    public static var purple: Color { fatalError() }
    public static var pink: Color { fatalError() }
    public static var brown: Color { fatalError() }
    public static var white: Color { fatalError() }
    public static var gray: Color { fatalError() }
    public static var black: Color { fatalError() }
    public static var clear: Color { fatalError() }
    public static var primary: Color { fatalError() }
    public static var secondary: Color { fatalError() }
    public static var accentColor: Color { fatalError() }
}
extension ShapeStyle where Self == Color {
    public static var red: Color { fatalError() }
    public static var orange: Color { fatalError() }
    public static var yellow: Color { fatalError() }
    public static var green: Color { fatalError() }
    public static var mint: Color { fatalError() }
    public static var teal: Color { fatalError() }
    public static var cyan: Color { fatalError() }
    public static var blue: Color { fatalError() }
    public static var indigo: Color { fatalError() }
    public static var purple: Color { fatalError() }
    public static var pink: Color { fatalError() }
    public static var brown: Color { fatalError() }
    public static var white: Color { fatalError() }
    public static var gray: Color { fatalError() }
    public static var black: Color { fatalError() }
    public static var clear: Color { fatalError() }
}
public struct Gradient: Hashable, Sendable {
    public struct Stop: Hashable, Sendable { public init(color: Color, location: CGFloat) { fatalError() } }
    public init(colors: [Color]) { fatalError() }
    public init(stops: [Stop]) { fatalError() }
}
public struct AnyGradient: ShapeStyle, Hashable {}
public struct LinearGradient: ShapeStyle, View {
    public typealias Body = Never
    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) { fatalError() }
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) { fatalError() }
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) { fatalError() }
}

// ---- Font ----
public struct Font: Hashable, Sendable {
    public struct Weight: Hashable, Sendable {
        public static let ultraLight = Weight(), thin = Weight(), light = Weight(), regular = Weight(), medium = Weight(), semibold = Weight(), bold = Weight(), heavy = Weight(), black = Weight()
    }
    public struct Width: Hashable, Sendable {
        public var value: CGFloat
        public init(_ value: CGFloat) { fatalError() }
        public init() { value = 0 }
        public static let compressed = Width(), condensed = Width(), standard = Width(), expanded = Width()
    }
    public enum Design: Hashable, Sendable { case `default`, serif, rounded, monospaced }
    public enum TextStyle: CaseIterable, Sendable, Hashable { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }
    public enum Leading: Sendable { case standard, tight, loose }
    public static let largeTitle = Font(), title = Font(), title2 = Font(), title3 = Font(), headline = Font(), subheadline = Font(), body = Font(), callout = Font(), footnote = Font(), caption = Font(), caption2 = Font()
    public static func system(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font { fatalError() }
    public static func system(_ style: Font.TextStyle, design: Font.Design? = nil, weight: Font.Weight? = nil) -> Font { fatalError() }
    public static func custom(_ name: String, size: CGFloat) -> Font { fatalError() }
    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font { fatalError() }
    public init(_ font: UIFont) { fatalError() }
    init() {}
    public func weight(_ weight: Font.Weight) -> Font { fatalError() }
    public func width(_ width: Font.Width) -> Font { fatalError() }
    public func bold() -> Font { fatalError() }
    public func italic() -> Font { fatalError() }
    public func monospacedDigit() -> Font { fatalError() }
    public func monospaced() -> Font { fatalError() }
    public func smallCaps() -> Font { fatalError() }
    public func leading(_ leading: Font.Leading) -> Font { fatalError() }
}

// ---- Image ----
public struct Image: Equatable, Sendable, View {
    public typealias Body = Never
    public init(_ name: String, bundle: Bundle? = nil) { fatalError() }
    public init(systemName: String) { fatalError() }
    public init(systemName: String, variableValue: Double?) { fatalError() }
    public init(_ name: String, variableValue: Double?, bundle: Bundle? = nil) { fatalError() }
    public init(decorative name: String, bundle: Bundle? = nil) { fatalError() }
    public init(_ name: String, bundle: Bundle? = nil, label: Text) { fatalError() }
    public init(uiImage: UIImage) { fatalError() }
    public enum ResizingMode: Sendable { case tile, stretch }
    public enum TemplateRenderingMode: Sendable { case template, original }
    public enum Interpolation: Sendable { case none, low, medium, high }
    public enum Scale: Sendable { case small, medium, large }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Image.ResizingMode = .stretch) -> Image { fatalError() }
    public func renderingMode(_ renderingMode: Image.TemplateRenderingMode?) -> Image { fatalError() }
    public func interpolation(_ interpolation: Image.Interpolation) -> Image { fatalError() }
}
public struct SymbolRenderingMode: Sendable {
    public static var monochrome: SymbolRenderingMode { fatalError() }
    public static var multicolor: SymbolRenderingMode { fatalError() }
    public static var hierarchical: SymbolRenderingMode { fatalError() }
    public static var palette: SymbolRenderingMode { fatalError() }
}
public struct SymbolVariants: Hashable, Sendable {
    public static var none: SymbolVariants { fatalError() }
    public static var fill: SymbolVariants { fatalError() }
    public static var circle: SymbolVariants { fatalError() }
    public static var square: SymbolVariants { fatalError() }
    public static var slash: SymbolVariants { fatalError() }
}

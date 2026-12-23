import Foundation
@_exported import SwiftUI

@MainActor @preconcurrency public protocol ChartContent {
    associatedtype Body: ChartContent
    @ChartContentBuilder @MainActor var body: Self.Body { get }
}
extension Never: ChartContent {}
public struct _CC: ChartContent { public typealias Body = Never; public var body: Never { fatalError() }; nonisolated public init() { fatalError() } }
@resultBuilder public struct ChartContentBuilder {
    public static func buildExpression<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock() -> _CC { fatalError() }
    public static func buildBlock<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock<each C: ChartContent>(_ content: repeat each C) -> _CC { fatalError() }
    public static func buildIf<C: ChartContent>(_ content: C?) -> C? { content }
    public static func buildEither<T: ChartContent>(first: T) -> _CC { fatalError() }
    public static func buildEither<F: ChartContent>(second: F) -> _CC { fatalError() }
    public static func buildLimitedAvailability<C: ChartContent>(_ content: C) -> _CC { fatalError() }
}
extension Optional: ChartContent where Wrapped: ChartContent { public var body: Never { fatalError() } }
extension ForEach: ChartContent where Content: ChartContent { public var body: Never { fatalError() } }
extension ForEach where ID == Data.Element.ID, Content: ChartContent, Data.Element: Identifiable {
    public init(_ data: Data, @ChartContentBuilder content: @escaping (Data.Element) -> Content) { fatalError() }
}
extension ForEach where Content: ChartContent {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ChartContentBuilder content: @escaping (Data.Element) -> Content) { fatalError() }
}
extension ForEach where Data == Range<Int>, ID == Int, Content: ChartContent {
    public init(_ data: Range<Int>, @ChartContentBuilder content: @escaping (Int) -> Content) { fatalError() }
}
public struct Plot<Content: ChartContent>: ChartContent { public typealias Body = Never; public var body: Never { fatalError() }; nonisolated public init(@ChartContentBuilder content: () -> Content) { fatalError() } }

public struct Chart<Content: ChartContent>: View {
    public typealias Body = Never
    public init(@ChartContentBuilder content: () -> Content) { fatalError() }
    public init<Data: RandomAccessCollection, C: ChartContent>(_ data: Data, @ChartContentBuilder content: @escaping (Data.Element) -> C) where Content == ForEach<Data, Data.Element.ID, C>, Data.Element: Identifiable { fatalError() }
    public init<Data: RandomAccessCollection, ID: Hashable, C: ChartContent>(_ data: Data, id: KeyPath<Data.Element, ID>, @ChartContentBuilder content: @escaping (Data.Element) -> C) where Content == ForEach<Data, ID, C> { fatalError() }
}

public protocol Plottable { associatedtype PrimitivePlottable; var primitivePlottable: PrimitivePlottable { get }; init?(primitivePlottable: PrimitivePlottable) }
extension Int: Plottable { public var primitivePlottable: Int { self }; public init?(primitivePlottable: Int) { self = primitivePlottable } }
extension Double: Plottable { public var primitivePlottable: Double { self }; public init?(primitivePlottable: Double) { self = primitivePlottable } }
extension Float: Plottable { public var primitivePlottable: Float { self }; public init?(primitivePlottable: Float) { self = primitivePlottable } }
extension String: Plottable { public var primitivePlottable: String { self }; public init?(primitivePlottable: String) { self = primitivePlottable } }
extension Date: Plottable { public var primitivePlottable: Date { self }; public init?(primitivePlottable: Date) { self = primitivePlottable } }
extension Decimal: Plottable { public var primitivePlottable: Decimal { self }; public init?(primitivePlottable: Decimal) { self = primitivePlottable } }
extension Plottable where Self: RawRepresentable, RawValue: Plottable { public var primitivePlottable: RawValue { rawValue }; public init?(primitivePlottable: RawValue) { self.init(rawValue: primitivePlottable) } }

public struct PlottableValue<Value: Plottable> {
    public static func value(_ labelKey: LocalizedStringKey, _ value: Value) -> PlottableValue<Value> { fatalError() }
    @_disfavoredOverload public static func value<S: StringProtocol>(_ label: S, _ value: Value) -> PlottableValue<Value> { fatalError() }
    public static func value(_ label: Text, _ value: Value) -> PlottableValue<Value> { fatalError() }
}
extension PlottableValue where Value == Date {
    public static func value(_ labelKey: LocalizedStringKey, _ value: Date, unit: Calendar.Component, calendar: Calendar? = nil) -> PlottableValue<Date> { fatalError() }
    @_disfavoredOverload public static func value<S: StringProtocol>(_ label: S, _ value: Date, unit: Calendar.Component, calendar: Calendar? = nil) -> PlottableValue<Date> { fatalError() }
}
public struct MarkDimension: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, Sendable {
    public init(integerLiteral value: Int) { fatalError() }
    public init(floatLiteral value: Double) { fatalError() }
    public static var automatic: MarkDimension { fatalError() }
    public static func fixed(_ value: CGFloat) -> MarkDimension { fatalError() }
    public static func ratio(_ ratio: CGFloat) -> MarkDimension { fatalError() }
    public static func inset(_ value: CGFloat) -> MarkDimension { fatalError() }
}
public struct MarkStackingMethod: Sendable { public static var standard: Self { fatalError() }; public static var normalized: Self { fatalError() }; public static var center: Self { fatalError() }; public static var unstacked: Self { fatalError() } }

public struct LineMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable, S: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, series: PlottableValue<S>) { fatalError() }
}
public struct PointMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable>(x: PlottableValue<X>, y: CGFloat? = nil) { fatalError() }
    nonisolated public init<Y: Plottable>(x: CGFloat? = nil, y: PlottableValue<Y>) { fatalError() }
}
public struct AreaMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, stacking: MarkStackingMethod = .standard) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable, S: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, series: PlottableValue<S>, stacking: MarkStackingMethod = .standard) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable, S: Plottable>(x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>, series: PlottableValue<S>) { fatalError() }
}
public struct BarMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, width: MarkDimension = .automatic, height: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>, width: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(xStart: PlottableValue<X>, xEnd: PlottableValue<X>, y: PlottableValue<Y>, height: MarkDimension = .automatic) { fatalError() }
    nonisolated public init<X: Plottable>(x: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil, width: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard) { fatalError() }
    nonisolated public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, y: PlottableValue<Y>, height: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard) { fatalError() }
}
public struct RuleMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable>(x: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil) { fatalError() }
    nonisolated public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, y: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(xStart: PlottableValue<X>, xEnd: PlottableValue<X>, y: PlottableValue<Y>) { fatalError() }
}
public struct RectangleMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>, width: MarkDimension = .automatic, height: MarkDimension = .automatic) { fatalError() }
    nonisolated public init<X: Plottable, Y: Plottable>(xStart: PlottableValue<X>, xEnd: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>) { fatalError() }
    nonisolated public init<X: Plottable>(xStart: PlottableValue<X>, xEnd: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil) { fatalError() }
    nonisolated public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>) { fatalError() }
}
public struct SectorMark: ChartContent {
    public typealias Body = Never; public var body: Never { fatalError() }
    nonisolated public init<A: Plottable>(angle: PlottableValue<A>, innerRadius: MarkDimension = .automatic, outerRadius: MarkDimension = .automatic, angularInset: CGFloat? = nil) { fatalError() }
}
public struct InterpolationMethod: Sendable { public static var linear: Self { fatalError() }; public static var catmullRom: Self { fatalError() }; public static var cardinal: Self { fatalError() }; public static var monotone: Self { fatalError() }; public static var stepStart: Self { fatalError() }; public static var stepCenter: Self { fatalError() }; public static var stepEnd: Self { fatalError() } }
public protocol ChartSymbolShape: Shape {}
public struct BasicChartSymbolShape: ChartSymbolShape {
    public func path(in rect: CGRect) -> Path { fatalError() }
    public static var circle: BasicChartSymbolShape { fatalError() }
    public static var square: BasicChartSymbolShape { fatalError() }
    public static var triangle: BasicChartSymbolShape { fatalError() }
    public static var diamond: BasicChartSymbolShape { fatalError() }
    public static var pentagon: BasicChartSymbolShape { fatalError() }
    public static var plus: BasicChartSymbolShape { fatalError() }
    public static var cross: BasicChartSymbolShape { fatalError() }
    public static var asterisk: BasicChartSymbolShape { fatalError() }
}
extension ChartSymbolShape where Self == BasicChartSymbolShape {
    public static var circle: BasicChartSymbolShape { fatalError() }
    public static var square: BasicChartSymbolShape { fatalError() }
    public static var diamond: BasicChartSymbolShape { fatalError() }
    public static var triangle: BasicChartSymbolShape { fatalError() }
}
public struct AnnotationPosition: Sendable {
    public static var automatic: Self { fatalError() }; public static var overlay: Self { fatalError() }
    public static var top: Self { fatalError() }; public static var bottom: Self { fatalError() }; public static var leading: Self { fatalError() }; public static var trailing: Self { fatalError() }
    public static var topLeading: Self { fatalError() }; public static var topTrailing: Self { fatalError() }; public static var bottomLeading: Self { fatalError() }; public static var bottomTrailing: Self { fatalError() }
}
public struct AnnotationContext {}
public struct AnnotationOverflowResolution: Sendable {
    public struct Strategy: Sendable { public static var automatic: Self { fatalError() }; public static var disabled: Self { fatalError() }; public static var fit: Self { fatalError() }; public static func fit(to boundary: Boundary) -> Self { fatalError() }; public static var padScale: Self { fatalError() } }
    public struct Boundary: Sendable { public static var automatic: Self { fatalError() }; public static var chart: Self { fatalError() }; public static var plot: Self { fatalError() } }
    public init(x: Strategy = .automatic, y: Strategy = .automatic) {}
}
extension ChartContent {
    nonisolated public func foregroundStyle<S: ShapeStyle>(_ style: S) -> _CC { fatalError() }
    nonisolated public func foregroundStyle<D: Plottable>(by value: PlottableValue<D>) -> _CC { fatalError() }
    nonisolated public func opacity(_ value: Double) -> _CC { fatalError() }
    nonisolated public func cornerRadius(_ radius: CGFloat, style: RoundedCornerStyle = .continuous) -> _CC { fatalError() }
    nonisolated public func lineStyle(_ style: StrokeStyle) -> _CC { fatalError() }
    nonisolated public func lineStyle<D: Plottable>(by value: PlottableValue<D>) -> _CC { fatalError() }
    nonisolated public func interpolationMethod(_ method: InterpolationMethod) -> _CC { fatalError() }
    nonisolated public func symbol<S: ChartSymbolShape>(_ symbol: S) -> _CC { fatalError() }
    nonisolated public func symbol<V: View>(@ViewBuilder symbol: () -> V) -> _CC { fatalError() }
    nonisolated public func symbol<D: Plottable>(by value: PlottableValue<D>) -> _CC { fatalError() }
    nonisolated public func symbolSize(_ size: CGFloat) -> _CC { fatalError() }
    nonisolated public func symbolSize(_ size: CGSize) -> _CC { fatalError() }
    nonisolated public func position<P: Plottable>(by value: PlottableValue<P>, axis: Axis? = nil, span: MarkDimension = .automatic) -> _CC { fatalError() }
    nonisolated public func offset(x: CGFloat = 0, y: CGFloat = 0) -> _CC { fatalError() }
    nonisolated public func zIndex(_ value: Double) -> _CC { fatalError() }
    nonisolated public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> _CC { fatalError() }
    nonisolated public func alignsMarkStylesWithPlotArea(_ aligns: Bool = true) -> _CC { fatalError() }
    nonisolated public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: @escaping () -> C) -> _CC { fatalError() }
    nonisolated public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: @escaping (AnnotationContext) -> C) -> _CC { fatalError() }
    nonisolated public func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, overflowResolution: AnnotationOverflowResolution, @ViewBuilder content: @escaping () -> C) -> _CC { fatalError() }
    nonisolated public func accessibilityLabel(_ label: Text) -> _CC { fatalError() }
    nonisolated public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> _CC { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityLabel<S: StringProtocol>(_ label: S) -> _CC { fatalError() }
    nonisolated public func accessibilityValue(_ value: Text) -> _CC { fatalError() }
    nonisolated public func accessibilityValue(_ valueKey: LocalizedStringKey) -> _CC { fatalError() }
    @_disfavoredOverload nonisolated public func accessibilityValue<S: StringProtocol>(_ value: S) -> _CC { fatalError() }
    nonisolated public func accessibilityHidden(_ hidden: Bool) -> _CC { fatalError() }
}

// ---- Axes ----
@MainActor @preconcurrency public protocol AxisContent {}
@MainActor @preconcurrency public protocol AxisMark {}
public struct _AC: AxisContent { public init() {} }
public struct _AM: AxisMark { public init() {} }
@resultBuilder public struct AxisContentBuilder {
    public static func buildBlock<C: AxisContent>(_ content: C) -> C { content }
    public static func buildBlock<each C: AxisContent>(_ content: repeat each C) -> _AC { fatalError() }
    public static func buildIf<C: AxisContent>(_ content: C?) -> _AC { fatalError() }
    public static func buildEither<C: AxisContent>(first: C) -> _AC { fatalError() }
    public static func buildEither<C: AxisContent>(second: C) -> _AC { fatalError() }
}
@resultBuilder public struct AxisMarkBuilder {
    public static func buildBlock<C: AxisMark>(_ content: C) -> C { content }
    public static func buildBlock<each C: AxisMark>(_ content: repeat each C) -> _AM { fatalError() }
    public static func buildIf<C: AxisMark>(_ content: C?) -> _AM { fatalError() }
    public static func buildEither<C: AxisMark>(first: C) -> _AM { fatalError() }
    public static func buildEither<C: AxisMark>(second: C) -> _AM { fatalError() }
}
public struct AxisValue {
    public var index: Int { fatalError() }
    public var count: Int { fatalError() }
    public func `as`<P: Plottable>(_ type: P.Type) -> P? { fatalError() }
}
public struct AxisMarkPreset: Sendable { public static var automatic: Self { fatalError() }; public static var extended: Self { fatalError() }; public static var aligned: Self { fatalError() }; public static var inset: Self { fatalError() } }
public struct AxisMarkPosition: Sendable { public static var automatic: Self { fatalError() }; public static var leading: Self { fatalError() }; public static var trailing: Self { fatalError() }; public static var top: Self { fatalError() }; public static var bottom: Self { fatalError() } }
public struct AxisMarkValues: Sendable {
    public static var automatic: AxisMarkValues { fatalError() }
    public static func automatic(desiredCount: Int? = nil, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil) -> AxisMarkValues { fatalError() }
    public static func stride(by stepSize: Double, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil) -> AxisMarkValues { fatalError() }
    public static func stride(by component: Calendar.Component, count: Int = 1, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil, calendar: Calendar? = nil) -> AxisMarkValues { fatalError() }
}
public struct AxisMarks<Content: AxisMark>: AxisContent {
    nonisolated public init(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic, @AxisMarkBuilder content: @escaping (AxisValue) -> Content) { fatalError() }
    nonisolated public init<P: Plottable>(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: [P], @AxisMarkBuilder content: @escaping (AxisValue) -> Content) { fatalError() }
}
extension AxisMarks where Content == _AM {
    nonisolated public init(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic) { fatalError() }
    nonisolated public init<P: Plottable>(preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: [P]) { fatalError() }
    nonisolated public init<F: FormatStyle>(format: F, preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic) where F.FormatInput: Plottable, F.FormatOutput == String { fatalError() }
}
public struct AxisValueLabel<Content: View>: AxisMark {}
extension AxisValueLabel where Content == _M {
    nonisolated public init(centered: Bool? = nil, anchor: UnitPoint? = nil, multiLabelAlignment: Alignment? = nil, verticalSpacing: CGFloat? = nil, horizontalSpacing: CGFloat? = nil) { fatalError() }
    nonisolated public init<F: FormatStyle>(format: F, centered: Bool? = nil, anchor: UnitPoint? = nil) where F.FormatInput: Plottable, F.FormatOutput == String { fatalError() }
}
extension AxisValueLabel {
    nonisolated public init(centered: Bool? = nil, anchor: UnitPoint? = nil, @ViewBuilder content: () -> Content) { fatalError() }
}
extension AxisValueLabel where Content == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, centered: Bool? = nil, anchor: UnitPoint? = nil) { fatalError() }
    @_disfavoredOverload nonisolated public init<S: StringProtocol>(_ title: S, centered: Bool? = nil, anchor: UnitPoint? = nil) { fatalError() }
}
public struct AxisGridLine: AxisMark {
    nonisolated public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) { fatalError() }
    nonisolated public func foregroundStyle<S: ShapeStyle>(_ style: S) -> _AM { fatalError() }
}
public struct AxisTick: AxisMark {
    public struct Length: ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral { public init(floatLiteral: Double) {}; public init(integerLiteral: Int) {} }
    nonisolated public init(centered: Bool? = nil, length: Length = 5, stroke: StrokeStyle? = nil) { fatalError() }
    nonisolated public func foregroundStyle<S: ShapeStyle>(_ style: S) -> _AM { fatalError() }
}
extension AxisValueLabel {
    nonisolated public func font(_ font: Font?) -> _AM { fatalError() }
    nonisolated public func foregroundStyle<S: ShapeStyle>(_ style: S) -> _AM { fatalError() }
}

public struct ScaleType: Sendable { public static var linear: Self { fatalError() }; public static var log: Self { fatalError() }; public static var date: Self { fatalError() }; public static var category: Self { fatalError() } }
public protocol ScaleDomain {}
public struct AutomaticScaleDomain: ScaleDomain {}
extension Array: ScaleDomain where Element: Plottable {}
extension ClosedRange: ScaleDomain where Bound: Plottable {}
extension ScaleDomain where Self == AutomaticScaleDomain {
    public static var automatic: AutomaticScaleDomain { fatalError() }
    public static func automatic(includesZero: Bool? = nil, reversed: Bool? = nil) -> AutomaticScaleDomain { fatalError() }
}
public protocol PositionScaleRange {}
public struct PlotDimensionScaleRange: PositionScaleRange {}
extension PositionScaleRange where Self == PlotDimensionScaleRange { public static func plotDimension(padding: CGFloat) -> PlotDimensionScaleRange { fatalError() }; public static func plotDimension(startPadding: CGFloat = 0, endPadding: CGFloat = 0) -> PlotDimensionScaleRange { fatalError() } }

public struct ChartProxy {
    public var plotSize: CGSize { fatalError() }
    public var plotFrame: Anchor<CGRect>? { fatalError() }
    public var plotContainerFrame: Anchor<CGRect>? { fatalError() }
    public func position<P: Plottable>(forX value: P) -> CGFloat? { fatalError() }
    public func position<P: Plottable>(forY value: P) -> CGFloat? { fatalError() }
    public func value<P: Plottable>(atX position: CGFloat, as type: P.Type = P.self) -> P? { fatalError() }
    public func value<P: Plottable>(atY position: CGFloat, as type: P.Type = P.self) -> P? { fatalError() }
    public func selectXValue(at position: CGFloat) { fatalError() }
}
public struct ChartPlotContent: View { public typealias Body = Never }
extension GeometryProxy { public subscript<T>(anchor: Anchor<T>) -> T { fatalError() } }

extension View {
    public func chartXAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _M() }
    public func chartYAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _M() }
    public func chartXAxis(_ visibility: Visibility) -> some View { _M() }
    public func chartYAxis(_ visibility: Visibility) -> some View { _M() }
    public func chartXAxisLabel(_ titleKey: LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> some View { _M() }
    public func chartYAxisLabel(_ titleKey: LocalizedStringKey, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> some View { _M() }
    @_disfavoredOverload public func chartXAxisLabel<S: StringProtocol>(_ title: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> some View { _M() }
    @_disfavoredOverload public func chartYAxisLabel<S: StringProtocol>(_ title: S, position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> some View { _M() }
    public func chartXScale<D: ScaleDomain>(domain: D, type: ScaleType? = nil) -> some View { _M() }
    public func chartYScale<D: ScaleDomain>(domain: D, type: ScaleType? = nil) -> some View { _M() }
    public func chartXScale<D: ScaleDomain, R: PositionScaleRange>(domain: D, range: R, type: ScaleType? = nil) -> some View { _M() }
    public func chartYScale<D: ScaleDomain, R: PositionScaleRange>(domain: D, range: R, type: ScaleType? = nil) -> some View { _M() }
    public func chartXScale<R: PositionScaleRange>(range: R, type: ScaleType? = nil) -> some View { _M() }
    public func chartForegroundStyleScale<D: Plottable & Hashable, S: ShapeStyle>(_ mapping: KeyValuePairs<D, S>) -> some View { _M() }
    public func chartForegroundStyleScale<D: Sequence, R: Sequence>(domain: D, range: R) -> some View where D.Element: Plottable, R.Element: ShapeStyle { _M() }
    public func chartSymbolScale<D: Plottable & Hashable, S: ChartSymbolShape>(_ mapping: KeyValuePairs<D, S>) -> some View { _M() }
    public func chartLegend(_ visibility: Visibility) -> some View { _M() }
    public func chartLegend(position: AnnotationPosition = .automatic, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> some View { _M() }
    public func chartXSelection<P: Plottable>(value: Binding<P?>) -> some View { _M() }
    public func chartYSelection<P: Plottable>(value: Binding<P?>) -> some View { _M() }
    public func chartXSelection<P: Plottable & Comparable>(range: Binding<ClosedRange<P>?>) -> some View { _M() }
    public func chartAngleSelection<P: Plottable>(value: Binding<P?>) -> some View { _M() }
    public func chartOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> some View { _M() }
    public func chartBackground<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> some View { _M() }
    public func chartPlotStyle<C: View>(@ViewBuilder content: @escaping (ChartPlotContent) -> C) -> some View { _M() }
    public func chartScrollableAxes(_ axes: Axis.Set) -> some View { _M() }
    public func chartXVisibleDomain<P: Plottable & Numeric>(length: P) -> some View { _M() }
    public func chartScrollPosition<P: Plottable>(x: Binding<P>) -> some View { _M() }
    public func chartScrollPosition(initialX: some Plottable) -> some View { _M() }
}

import Foundation
@_exported import SwiftUI
#if !WATCH_STUB
import ActivityKit
#endif

@MainActor @preconcurrency public protocol Widget {
    associatedtype Body: WidgetConfiguration
    @MainActor @preconcurrency var body: Self.Body { get }
    @MainActor @preconcurrency init()
}
extension Widget { @MainActor public static func main() { fatalError() } }
@MainActor @preconcurrency public protocol WidgetBundle {
    associatedtype Body: Widget
    @WidgetBundleBuilder @MainActor @preconcurrency var body: Self.Body { get }
    @MainActor @preconcurrency init()
}
extension WidgetBundle { @MainActor public static func main() { fatalError() } }
public struct _W: Widget { public init() {}; public var body: _WC { fatalError() } }
@resultBuilder public struct WidgetBundleBuilder {
    public static func buildBlock<W: Widget>(_ content: W) -> W { content }
    public static func buildBlock<W0: Widget, W1: Widget>(_ c0: W0, _ c1: W1) -> _W { fatalError() }
    public static func buildBlock<W0: Widget, W1: Widget, W2: Widget>(_ c0: W0, _ c1: W1, _ c2: W2) -> _W { fatalError() }
    public static func buildBlock<W0: Widget, W1: Widget, W2: Widget, W3: Widget>(_ c0: W0, _ c1: W1, _ c2: W2, _ c3: W3) -> _W { fatalError() }
}
@MainActor @preconcurrency public protocol WidgetConfiguration { associatedtype Body: WidgetConfiguration; @MainActor var body: Self.Body { get } }
extension Never: WidgetConfiguration {}
public struct _WC: WidgetConfiguration { public typealias Body = Never; public var body: Never { fatalError() } }
public enum WidgetFamily: Sendable, CaseIterable { case systemSmall, systemMedium, systemLarge, accessoryCircular, accessoryRectangular, accessoryInline }
extension WidgetConfiguration {
    public func configurationDisplayName(_ displayNameKey: LocalizedStringKey) -> _WC { fatalError() }
    @_disfavoredOverload public func configurationDisplayName<S: StringProtocol>(_ displayName: S) -> _WC { fatalError() }
    public func description(_ descriptionKey: LocalizedStringKey) -> _WC { fatalError() }
    @_disfavoredOverload public func description<S: StringProtocol>(_ description: S) -> _WC { fatalError() }
    public func supportedFamilies(_ families: [WidgetFamily]) -> _WC { fatalError() }
    public func contentMarginsDisabled() -> _WC { fatalError() }
}
extension ContainerBackgroundPlacement { public static var widget: ContainerBackgroundPlacement { fatalError() } }
extension View {
    public func widgetURL(_ url: URL?) -> some View { _M() }
    public func widgetAccentable(_ accentable: Bool = true) -> some View { _M() }
}
public struct WidgetRenderingMode: Sendable, Equatable { public static var fullColor: Self { fatalError() }; public static var accented: Self { fatalError() }; public static var vibrant: Self { fatalError() } }
extension EnvironmentValues {
    public var widgetFamily: WidgetFamily { fatalError() }
    public var widgetRenderingMode: WidgetRenderingMode { fatalError() }
}
public struct AccessoryWidgetBackground: View { public typealias Body = Never; public init() {} }
public struct WidgetCenter: Sendable { public static let shared = WidgetCenter(); public func reloadAllTimelines() { fatalError() }; public func reloadTimelines(ofKind kind: String) { fatalError() } }

public protocol TimelineEntry { var date: Date { get } }
public struct Timeline<EntryType: TimelineEntry> {
    public init(entries: [EntryType], policy: TimelineReloadPolicy) { fatalError() }
}
public struct TimelineReloadPolicy: Sendable { public static var atEnd: Self { fatalError() }; public static var never: Self { fatalError() }; public static func after(_ date: Date) -> Self { fatalError() } }
public struct TimelineProviderContext { public var family: WidgetFamily { fatalError() }; public var isPreview: Bool { fatalError() } }
public protocol TimelineProvider {
    associatedtype Entry: TimelineEntry
    typealias Context = TimelineProviderContext
    func placeholder(in context: Context) -> Entry
    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void)
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void)
}
public struct StaticConfiguration<Content: View>: WidgetConfiguration {
    public typealias Body = Never; public var body: Never { fatalError() }
    public init<Provider: TimelineProvider>(kind: String, provider: Provider, @ViewBuilder content: @escaping (Provider.Entry) -> Content) { fatalError() }
}

#if !WATCH_STUB
public struct ActivityViewContext<Attributes: ActivityAttributes> {
    public var attributes: Attributes { fatalError() }
    public var state: Attributes.ContentState { fatalError() }
    public var activityID: String { fatalError() }
    public var isStale: Bool { fatalError() }
}
public struct ActivityConfiguration<Attributes: ActivityAttributes>: WidgetConfiguration {
    public typealias Body = Never; public var body: Never { fatalError() }
    public init<Content: View>(for attributesType: Attributes.Type, @ViewBuilder content: @escaping (ActivityViewContext<Attributes>) -> Content, dynamicIsland: @escaping (ActivityViewContext<Attributes>) -> DynamicIsland) { fatalError() }
}
public struct DynamicIslandExpandedContent<Content: View> {}
public struct DynamicIslandExpandedRegionPosition: Sendable {
    public static var leading: Self { fatalError() }
    public static var trailing: Self { fatalError() }
    public static var center: Self { fatalError() }
    public static var bottom: Self { fatalError() }
}
public struct DynamicIslandExpandedRegionVerticalPlacement: Sendable { public static var belowIfTooWide: Self { fatalError() } }
public struct DynamicIslandExpandedRegion<Content: View> {
    public init(_ position: DynamicIslandExpandedRegionPosition, priority: Double = 0, @ViewBuilder content: () -> Content) { fatalError() }
}
@resultBuilder public struct DynamicIslandExpandedContentBuilder {
    public static func buildExpression<V: View>(_ e: DynamicIslandExpandedRegion<V>) -> DynamicIslandExpandedContent<V> { fatalError() }
    public static func buildBlock<V: View>(_ c: DynamicIslandExpandedContent<V>) -> DynamicIslandExpandedContent<V> { c }
    public static func buildBlock<each V: View>(_ c: repeat DynamicIslandExpandedContent<each V>) -> DynamicIslandExpandedContent<_M> { fatalError() }
    public static func buildIf<V: View>(_ c: DynamicIslandExpandedContent<V>?) -> DynamicIslandExpandedContent<_M> { fatalError() }
    public static func buildEither<V: View>(first: DynamicIslandExpandedContent<V>) -> DynamicIslandExpandedContent<_M> { fatalError() }
    public static func buildEither<V: View>(second: DynamicIslandExpandedContent<V>) -> DynamicIslandExpandedContent<_M> { fatalError() }
}
public struct DynamicIsland {
    public init<Expanded: View, CompactLeading: View, CompactTrailing: View, Minimal: View>(@DynamicIslandExpandedContentBuilder expanded: @escaping () -> DynamicIslandExpandedContent<Expanded>, @ViewBuilder compactLeading: @escaping () -> CompactLeading, @ViewBuilder compactTrailing: @escaping () -> CompactTrailing, @ViewBuilder minimal: @escaping () -> Minimal) { fatalError() }
    public func widgetURL(_ url: URL?) -> DynamicIsland { fatalError() }
    public func keylineTint(_ color: Color?) -> DynamicIsland { fatalError() }
    public func contentMargins(_ edges: Edge.Set = .all, _ length: CGFloat, for mode: DynamicIslandMode) -> DynamicIsland { fatalError() }
}
public enum DynamicIslandMode: Sendable { case compactLeading, compactTrailing, expanded, minimal }
extension View {
    public func activityBackgroundTint(_ color: Color?) -> some View { _M() }
    public func activitySystemActionForegroundColor(_ color: Color?) -> some View { _M() }
    public func dynamicIsland(verticalPlacement: DynamicIslandExpandedRegionVerticalPlacement) -> some View { _M() }
}
#endif

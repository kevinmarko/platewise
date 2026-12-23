import Foundation

public struct Group<Content> { }
extension Group: View where Content: View { public typealias Body = Never; public init(@ViewBuilder content: () -> Content) { fatalError() } }
public struct VStack<Content: View>: View { public typealias Body = Never; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { fatalError() } }
public struct HStack<Content: View>: View { public typealias Body = Never; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { fatalError() } }
public struct ZStack<Content: View>: View { public typealias Body = Never; public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) { fatalError() } }
public struct PinnedScrollableViews: OptionSet, Sendable { public var rawValue: UInt32; public init(rawValue: UInt32) { fatalError() }; public static var sectionHeaders: PinnedScrollableViews { fatalError() }; public static var sectionFooters: PinnedScrollableViews { fatalError() } }
public struct LazyVStack<Content: View>: View { public typealias Body = Never; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = .init(), @ViewBuilder content: () -> Content) { fatalError() } }
public struct LazyHStack<Content: View>: View { public typealias Body = Never; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = .init(), @ViewBuilder content: () -> Content) { fatalError() } }
public struct GridItem: Sendable {
    public enum Size: Sendable { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity), adaptive(minimum: CGFloat, maximum: CGFloat = .infinity) }
    public init(_ size: GridItem.Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) { fatalError() }
}
public struct LazyVGrid<Content: View>: View { public typealias Body = Never; public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = .init(), @ViewBuilder content: () -> Content) { fatalError() } }
public struct LazyHGrid<Content: View>: View { public typealias Body = Never; public init(rows: [GridItem], alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = .init(), @ViewBuilder content: () -> Content) { fatalError() } }
public struct Grid<Content: View>: View { public typealias Body = Never; public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { fatalError() } }
public struct GridRow<Content: View>: View { public typealias Body = Never; public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) { fatalError() } }
public struct Spacer: View { public typealias Body = Never; public var minLength: CGFloat?; public init(minLength: CGFloat? = nil) { fatalError() } }
public struct Divider: View { public typealias Body = Never; public init() { fatalError() } }

public struct GeometryProxy {
    public var size: CGSize { fatalError() }
    public var safeAreaInsets: EdgeInsets { fatalError() }
    public func frame(in coordinateSpace: some CoordinateSpaceProtocol) -> CGRect { fatalError() }
    public func bounds(of coordinateSpace: NamedCoordinateSpace) -> CGRect? { fatalError() }
}
public struct GeometryReader<Content: View>: View { public typealias Body = Never; public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) { fatalError() } }
public enum CoordinateSpace { case global, local, named(AnyHashable) }
public protocol CoordinateSpaceProtocol {}
public struct GlobalCoordinateSpace: CoordinateSpaceProtocol { public init() {} }
public struct LocalCoordinateSpace: CoordinateSpaceProtocol { public init() {} }
public struct NamedCoordinateSpace: CoordinateSpaceProtocol, Equatable {}
extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace { public static var global: GlobalCoordinateSpace { fatalError() } }
extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace { public static var local: LocalCoordinateSpace { fatalError() } }
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    public static func named(_ name: some Hashable) -> NamedCoordinateSpace { fatalError() }
    public static func scrollView(axis: Axis) -> NamedCoordinateSpace { fatalError() }
    public static var scrollView: NamedCoordinateSpace { fatalError() }
}

// ---- ForEach ----
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> {
    public var data: Data
    public var content: (Data.Element) -> Content
}
extension ForEach: View where Content: View { public typealias Body = Never }
extension ForEach where ID == Data.Element.ID, Content: View, Data.Element: Identifiable {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) { fatalError() }
}
extension ForEach where Content: View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) { fatalError() }
}
extension ForEach where Data == Range<Int>, ID == Int, Content: View {
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) { fatalError() }
}
extension ForEach where Content: View {
    public init<C: MutableCollection & RandomAccessCollection>(_ data: Binding<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content) where Data == Binding<C>, ID == C.Element.ID, C.Element: Identifiable { fatalError() }
    public init<C: MutableCollection & RandomAccessCollection>(_ data: Binding<C>, id: KeyPath<C.Element, ID>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content) where Data == Binding<C> { fatalError() }
}
@MainActor @preconcurrency public protocol DynamicViewContent: View { associatedtype Data: Collection; var data: Data { get } }
extension ForEach: DynamicViewContent where Content: View {}
extension DynamicViewContent {
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> some DynamicViewContent { self }
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> some DynamicViewContent { self }
}
extension MutableCollection {
    public mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) { fatalError() }
}
extension RangeReplaceableCollection {
    public mutating func remove(atOffsets offsets: IndexSet) { fatalError() }
}

// ---- List / Form / Section ----
public struct List<SelectionValue: Hashable, Content: View>: View { public typealias Body = Never }
extension List {
    public init(selection: Binding<SelectionValue?>?, @ViewBuilder content: () -> Content) { fatalError() }
    public init(selection: Binding<Set<SelectionValue>>?, @ViewBuilder content: () -> Content) { fatalError() }
}
extension List where SelectionValue == Never {
    public init(@ViewBuilder content: () -> Content) { fatalError() }
    public init<Data: RandomAccessCollection, RowContent: View>(_ data: Data, @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent) where Content == ForEach<Data, Data.Element.ID, RowContent>, Data.Element: Identifiable { fatalError() }
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent) where Content == ForEach<Data, ID, RowContent> { fatalError() }
    public init<RowContent: View>(_ data: Range<Int>, @ViewBuilder rowContent: @escaping (Int) -> RowContent) where Content == ForEach<Range<Int>, Int, RowContent> { fatalError() }
    public init<C: MutableCollection & RandomAccessCollection, RowContent: View>(_ data: Binding<C>, @ViewBuilder rowContent: @escaping (Binding<C.Element>) -> RowContent) where Content == ForEach<Binding<C>, C.Element.ID, RowContent>, C.Element: Identifiable { fatalError() }
}
public protocol ListStyle {}
public struct DefaultListStyle: ListStyle { public init() {} }
public struct PlainListStyle: ListStyle { public init() {} }
extension ListStyle where Self == DefaultListStyle { public static var automatic: DefaultListStyle { fatalError() } }
extension ListStyle where Self == PlainListStyle { public static var plain: PlainListStyle { fatalError() } }
#if !WATCH_STUB
public struct InsetGroupedListStyle: ListStyle { public init() {} }
public struct GroupedListStyle: ListStyle { public init() {} }
public struct InsetListStyle: ListStyle { public init() {} }
public struct SidebarListStyle: ListStyle { public init() {} }
extension ListStyle where Self == InsetGroupedListStyle { public static var insetGrouped: InsetGroupedListStyle { fatalError() } }
extension ListStyle where Self == GroupedListStyle { public static var grouped: GroupedListStyle { fatalError() } }
extension ListStyle where Self == InsetListStyle { public static var inset: InsetListStyle { fatalError() } }
extension ListStyle where Self == SidebarListStyle { public static var sidebar: SidebarListStyle { fatalError() } }
#else
public struct CarouselListStyle: ListStyle { public init() {} }
public struct EllipticalListStyle: ListStyle { public init() {} }
extension ListStyle where Self == CarouselListStyle { public static var carousel: CarouselListStyle { fatalError() } }
extension ListStyle where Self == EllipticalListStyle { public static var elliptical: EllipticalListStyle { fatalError() } }
#endif

public struct Section<Parent, Content, Footer> {}
extension Section: View where Parent: View, Content: View, Footer: View {
    public typealias Body = Never
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent, @ViewBuilder footer: () -> Footer) { fatalError() }
}
extension Section where Parent == EmptyView, Content: View, Footer: View {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) { fatalError() }
    public init(footer: Footer, @ViewBuilder content: () -> Content) { fatalError() }
}
extension Section where Parent: View, Content: View, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) { fatalError() }
    public init(header: Parent, @ViewBuilder content: () -> Content) { fatalError() }
    public init(isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content, @ViewBuilder header: () -> Parent) { fatalError() }
}
extension Section where Parent == EmptyView, Content: View, Footer == EmptyView {
    public init(@ViewBuilder content: () -> Content) { fatalError() }
}
extension Section where Parent == Text, Content: View, Footer == EmptyView {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) { fatalError() }
}
public struct Form<Content: View>: View { public typealias Body = Never; public init(@ViewBuilder content: () -> Content) { fatalError() } }
public protocol FormStyle {}
public struct GroupedFormStyle: FormStyle { public init() {} }
extension FormStyle where Self == GroupedFormStyle { public static var grouped: GroupedFormStyle { fatalError() } }

public struct LabeledContent<Label: View, Content: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) { fatalError() }
}
extension LabeledContent where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) { fatalError() }
}
extension LabeledContent where Label == Text, Content == Text {
    public init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) { fatalError() }
    @_disfavoredOverload public init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) { fatalError() }
    public init<F: FormatStyle>(_ titleKey: LocalizedStringKey, value: F.FormatInput, format: F) where F.FormatInput: Equatable, F.FormatOutput == String { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol, F: FormatStyle>(_ title: S, value: F.FormatInput, format: F) where F.FormatInput: Equatable, F.FormatOutput == String { fatalError() }
}
#if !WATCH_STUB
public struct DisclosureGroup<Label: View, Content: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) { fatalError() }
    public init(isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) { fatalError() }
}
extension DisclosureGroup where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: @escaping () -> Content) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: @escaping () -> Content) { fatalError() }
    public init(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) { fatalError() }
}
#endif

// ---- Scroll ----
public struct ScrollView<Content: View>: View { public typealias Body = Never; public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) { fatalError() } }
public struct ScrollViewProxy { public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) { fatalError() } }
public struct ScrollViewReader<Content: View>: View { public typealias Body = Never; public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { fatalError() } }
public protocol ScrollTargetBehavior {}
public struct PagingScrollTargetBehavior: ScrollTargetBehavior { public init() {} }
public struct ViewAlignedScrollTargetBehavior: ScrollTargetBehavior {
    public struct LimitBehavior: Sendable { public static var automatic: LimitBehavior { fatalError() }; public static var always: LimitBehavior { fatalError() }; public static var never: LimitBehavior { fatalError() } }
    public init(limitBehavior: LimitBehavior = .automatic) {}
}
extension ScrollTargetBehavior where Self == PagingScrollTargetBehavior { public static var paging: PagingScrollTargetBehavior { fatalError() } }
extension ScrollTargetBehavior where Self == ViewAlignedScrollTargetBehavior {
    public static var viewAligned: ViewAlignedScrollTargetBehavior { fatalError() }
    public static func viewAligned(limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior) -> ViewAlignedScrollTargetBehavior { fatalError() }
}
public struct ScrollIndicatorVisibility: Sendable { public static var automatic: Self { fatalError() }; public static var visible: Self { fatalError() }; public static var hidden: Self { fatalError() }; public static var never: Self { fatalError() } }
public struct ScrollDismissesKeyboardMode: Sendable { public static var automatic: Self { fatalError() }; public static var immediately: Self { fatalError() }; public static var interactively: Self { fatalError() }; public static var never: Self { fatalError() } }
public struct ScrollBounceBehavior: Sendable { public static var automatic: Self { fatalError() }; public static var always: Self { fatalError() }; public static var basedOnSize: Self { fatalError() } }
public struct ContentMarginPlacement: Sendable { public static var automatic: Self { fatalError() }; public static var scrollContent: Self { fatalError() }; public static var scrollIndicators: Self { fatalError() } }

// ---- ViewThatFits / Unavailable / Timeline ----
public struct ViewThatFits<Content: View>: View { public typealias Body = Never; public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) { fatalError() } }
public struct SearchUnavailableContent { public struct Label: View { public typealias Body = Never }; public struct Description: View { public typealias Body = Never }; public struct Actions: View { public typealias Body = Never } }
public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) { fatalError() }
}
extension ContentUnavailableView where Label == SwiftUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    public init(_ title: LocalizedStringKey, systemImage name: String, description: Text? = nil) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage name: String, description: Text? = nil) { fatalError() }
}
extension ContentUnavailableView where Label == SearchUnavailableContent.Label, Description == SearchUnavailableContent.Description, Actions == SearchUnavailableContent.Actions {
    public static var search: ContentUnavailableView<Label, Description, Actions> { fatalError() }
    public static func search(text: String) -> ContentUnavailableView<Label, Description, Actions> { fatalError() }
}

public protocol TimelineSchedule { associatedtype Entries: Sequence where Entries.Element == Date; func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries }
public enum TimelineScheduleMode: Sendable { case normal, lowFrequency }
public struct PeriodicTimelineSchedule: TimelineSchedule { public init(from startDate: Date, by interval: TimeInterval) { fatalError() }; public func entries(from startDate: Date, mode: TimelineScheduleMode) -> [Date] { fatalError() } }
public struct EveryMinuteTimelineSchedule: TimelineSchedule { public init() {}; public func entries(from startDate: Date, mode: TimelineScheduleMode) -> [Date] { fatalError() } }
public struct AnimationTimelineSchedule: TimelineSchedule { public init(minimumInterval: Double? = nil, paused: Bool = false) {}; public func entries(from startDate: Date, mode: TimelineScheduleMode) -> [Date] { fatalError() } }
public struct ExplicitTimelineSchedule<Entries: Sequence>: TimelineSchedule where Entries.Element == Date { public init(_ dates: Entries) { fatalError() }; public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries { fatalError() } }
extension TimelineSchedule where Self == PeriodicTimelineSchedule { public static func periodic(from startDate: Date, by interval: TimeInterval) -> PeriodicTimelineSchedule { fatalError() } }
extension TimelineSchedule where Self == EveryMinuteTimelineSchedule { public static var everyMinute: EveryMinuteTimelineSchedule { fatalError() } }
extension TimelineSchedule where Self == AnimationTimelineSchedule {
    public static var animation: AnimationTimelineSchedule { fatalError() }
    public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule { fatalError() }
}
extension TimelineSchedule { public static func explicit<S: Sequence>(_ dates: S) -> ExplicitTimelineSchedule<S> where Self == ExplicitTimelineSchedule<S> { fatalError() } }
public struct TimelineViewDefaultContext { public enum Cadence: Comparable, Sendable { case live, seconds, minutes }; public var date: Date { fatalError() }; public var cadence: Cadence { fatalError() } }
public struct TimelineView<Schedule: TimelineSchedule, Content: View>: View {
    public typealias Body = Never
    public typealias Context = TimelineViewDefaultContext
    public init(_ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) { fatalError() }
}

// ---- Layout ----
public struct ProposedViewSize: Equatable, Sendable {
    public var width: CGFloat?, height: CGFloat?
    public init(width: CGFloat?, height: CGFloat?) { fatalError() }
    public init(_ size: CGSize) { fatalError() }
    public static var zero: ProposedViewSize { fatalError() }
    public static var unspecified: ProposedViewSize { fatalError() }
    public static var infinity: ProposedViewSize { fatalError() }
    public func replacingUnspecifiedDimensions(by size: CGSize = CGSize(width: 10, height: 10)) -> CGSize { fatalError() }
}
public struct ViewSpacing: Sendable { public static var zero: ViewSpacing { fatalError() }; public func distance(to next: ViewSpacing, along axis: Axis) -> CGFloat { fatalError() } }
public protocol LayoutValueKey { associatedtype Value; static var defaultValue: Value { get } }
public struct LayoutSubview: Equatable, Sendable {
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { fatalError() }
    public func dimensions(in proposal: ProposedViewSize) -> ViewDimensions { fatalError() }
    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) { fatalError() }
    public var spacing: ViewSpacing { fatalError() }
    public var priority: Double { fatalError() }
    public subscript<K: LayoutValueKey>(key: K.Type) -> K.Value { fatalError() }
}
public struct LayoutSubviews: Equatable, RandomAccessCollection, Sendable {
    public typealias Element = LayoutSubview
    public var startIndex: Int { fatalError() }
    public var endIndex: Int { fatalError() }
    public subscript(index: Int) -> LayoutSubview { fatalError() }
}
public protocol Layout: Animatable, Sendable {
    associatedtype Cache = Void
    typealias Subviews = LayoutSubviews
    func makeCache(subviews: Self.Subviews) -> Self.Cache
    func updateCache(_ cache: inout Self.Cache, subviews: Self.Subviews)
    func sizeThatFits(proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Self.Subviews, cache: inout Self.Cache)
}
extension Layout where Cache == Void { public func makeCache(subviews: Subviews) {} }
extension Layout {
    public func updateCache(_ cache: inout Cache, subviews: Subviews) {}
    @MainActor @preconcurrency public func callAsFunction<V: View>(@ViewBuilder _ content: () -> V) -> _M { fatalError() }
}
public struct AnyLayout: Layout {
    public init<L: Layout>(_ layout: L) { fatalError() }
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { fatalError() }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) { fatalError() }
}
public struct HStackLayout: Layout {
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil) {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { fatalError() }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) { fatalError() }
}
public struct VStackLayout: Layout {
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil) {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { fatalError() }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) { fatalError() }
}
public struct ZStackLayout: Layout {
    public init(alignment: Alignment = .center) {}
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize { fatalError() }
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) { fatalError() }
}

#if !WATCH_STUB
public struct GroupBox<Label: View, Content: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) { fatalError() }
}
extension GroupBox where Label == EmptyView { public init(@ViewBuilder content: () -> Content) { fatalError() } }
extension GroupBox where Label == SwiftUI.Label<Text, EmptyView> {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) { fatalError() }
}
#endif

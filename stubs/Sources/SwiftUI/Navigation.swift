import Foundation
import UniformTypeIdentifiers

public struct NavigationPath: Equatable {
    public struct CodableRepresentation: Codable {}
    public init() { fatalError() }
    public init<S: Sequence>(_ elements: S) where S.Element: Hashable { fatalError() }
    public init(_ codable: CodableRepresentation) { fatalError() }
    public var count: Int { fatalError() }
    public var isEmpty: Bool { fatalError() }
    public var codable: CodableRepresentation? { fatalError() }
    public mutating func append<V: Hashable>(_ value: V) { fatalError() }
    public mutating func removeLast(_ k: Int = 1) { fatalError() }
}
public struct NavigationStack<Data, Root: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder root: () -> Root) where Data == NavigationPath { fatalError() }
    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) where Data == NavigationPath { fatalError() }
    public init(path: Binding<Data>, @ViewBuilder root: () -> Root) where Data: MutableCollection, Data: RandomAccessCollection, Data: RangeReplaceableCollection, Data.Element: Hashable { fatalError() }
}
public struct NavigationLink<Label: View, Destination: View>: View {
    public typealias Body = Never
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) { fatalError() }
    public init(destination: Destination, @ViewBuilder label: () -> Label) { fatalError() }
}
extension NavigationLink where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder destination: () -> Destination) { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder destination: () -> Destination) { fatalError() }
}
extension NavigationLink where Destination == Never {
    public init<P: Hashable>(value: P?, @ViewBuilder label: () -> Label) { fatalError() }
    public init<P: Hashable & Codable>(value: P?, @ViewBuilder label: () -> Label) { fatalError() }
    public init<P: Hashable>(_ titleKey: LocalizedStringKey, value: P?) where Label == Text { fatalError() }
    @_disfavoredOverload public init<S: StringProtocol, P: Hashable>(_ title: S, value: P?) where Label == Text { fatalError() }
}
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View { public typealias Body = Never }
extension NavigationSplitView where Content == EmptyView { public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail) { fatalError() } }
public struct NavigationBarItem { public enum TitleDisplayMode: Sendable { case automatic, inline, large } }
public struct ToolbarTitleDisplayMode: Sendable { public static var automatic: Self { fatalError() }; public static var inline: Self { fatalError() }; public static var inlineLarge: Self { fatalError() } }

public struct TabView<SelectionValue: Hashable, Content: View>: View {
    public typealias Body = Never
    public init(selection: Binding<SelectionValue>?, @ViewBuilder content: () -> Content) { fatalError() }
}
extension TabView where SelectionValue == Int { public init(@ViewBuilder content: () -> Content) { fatalError() } }
public protocol TabViewStyle {}
public struct DefaultTabViewStyle: TabViewStyle { public init() {} }
public struct PageTabViewStyle: TabViewStyle {
    public struct IndexDisplayMode: Sendable { public static var automatic: Self { fatalError() }; public static var always: Self { fatalError() }; public static var never: Self { fatalError() } }
    public init(indexDisplayMode: IndexDisplayMode = .automatic) {}
}
extension TabViewStyle where Self == DefaultTabViewStyle { public static var automatic: DefaultTabViewStyle { fatalError() } }
extension TabViewStyle where Self == PageTabViewStyle {
    public static var page: PageTabViewStyle { fatalError() }
    public static func page(indexDisplayMode: PageTabViewStyle.IndexDisplayMode) -> PageTabViewStyle { fatalError() }
}
#if WATCH_STUB
public struct VerticalPageTabViewStyle: TabViewStyle { public init() {} }
extension TabViewStyle where Self == VerticalPageTabViewStyle { public static var verticalPage: VerticalPageTabViewStyle { fatalError() } }
#endif

// ---- Presentation ----
public struct PresentationDetent: Hashable, Sendable {
    public static var medium: PresentationDetent { fatalError() }
    public static var large: PresentationDetent { fatalError() }
    public static func height(_ height: CGFloat) -> PresentationDetent { fatalError() }
    public static func fraction(_ fraction: CGFloat) -> PresentationDetent { fatalError() }
}
public struct PresentationBackgroundInteraction: Sendable { public static var automatic: Self { fatalError() }; public static var enabled: Self { fatalError() }; public static var disabled: Self { fatalError() }; public static func enabled(upThrough: PresentationDetent) -> Self { fatalError() } }
public struct PresentationContentInteraction: Sendable { public static var automatic: Self { fatalError() }; public static var resizes: Self { fatalError() }; public static var scrolls: Self { fatalError() } }
public struct PresentationAdaptation: Sendable { public static var automatic: Self { fatalError() }; public static var none: Self { fatalError() }; public static var popover: Self { fatalError() }; public static var sheet: Self { fatalError() }; public static var fullScreenCover: Self { fatalError() } }
public enum PopoverAttachmentAnchor { case rect(Anchor<CGRect>.Source), point(UnitPoint) }
public struct Anchor<Value> { public struct Source {} }

// ---- Toolbar ----
@MainActor @preconcurrency public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    @ToolbarContentBuilder var body: Self.Body { get }
}
extension Never: ToolbarContent {}
public struct _TC: ToolbarContent { public typealias Body = Never; public var body: Never { fatalError() } }
public protocol CustomizableToolbarContent: ToolbarContent where Body: CustomizableToolbarContent {}
@resultBuilder public struct ToolbarContentBuilder {
    public static func buildExpression<Content: ToolbarContent>(_ content: Content) -> Content { content }
    public static func buildBlock<Content: ToolbarContent>(_ content: Content) -> Content { content }
    public static func buildBlock<each C: ToolbarContent>(_ content: repeat each C) -> _TC { fatalError() }
    public static func buildIf<Content: ToolbarContent>(_ content: Content?) -> Content? { content }
    public static func buildEither<T: ToolbarContent>(first: T) -> _TC { fatalError() }
    public static func buildEither<F: ToolbarContent>(second: F) -> _TC { fatalError() }
    public static func buildLimitedAvailability<Content: ToolbarContent>(_ content: Content) -> _TC { fatalError() }
}
extension Optional: ToolbarContent where Wrapped: ToolbarContent { public var body: Never { fatalError() } }
public struct ToolbarItemPlacement: Sendable {
    public static var automatic: ToolbarItemPlacement { fatalError() }
    public static var principal: ToolbarItemPlacement { fatalError() }
    public static var primaryAction: ToolbarItemPlacement { fatalError() }
    public static var confirmationAction: ToolbarItemPlacement { fatalError() }
    public static var cancellationAction: ToolbarItemPlacement { fatalError() }
    public static var destructiveAction: ToolbarItemPlacement { fatalError() }
    public static var topBarLeading: ToolbarItemPlacement { fatalError() }
    public static var topBarTrailing: ToolbarItemPlacement { fatalError() }
    public static var bottomBar: ToolbarItemPlacement { fatalError() }
    #if !WATCH_STUB
    public static var navigation: ToolbarItemPlacement { fatalError() }
    public static var secondaryAction: ToolbarItemPlacement { fatalError() }
    public static var status: ToolbarItemPlacement { fatalError() }
    public static var keyboard: ToolbarItemPlacement { fatalError() }
    public static var navigationBarLeading: ToolbarItemPlacement { fatalError() }
    public static var navigationBarTrailing: ToolbarItemPlacement { fatalError() }
    #endif
}
public struct ToolbarItem<ID, Content: View>: ToolbarContent {
    public typealias Body = Never
    public var body: Never { fatalError() }
}
extension ToolbarItem where ID == () { nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) { fatalError() } }
public struct ToolbarItemGroup<Content: View>: ToolbarContent {
    public typealias Body = Never
    public var body: Never { fatalError() }
    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) { fatalError() }
}
public struct ToolbarPlacement: Sendable {
    public static var automatic: ToolbarPlacement { fatalError() }
    public static var navigationBar: ToolbarPlacement { fatalError() }
    public static var bottomBar: ToolbarPlacement { fatalError() }
    public static var tabBar: ToolbarPlacement { fatalError() }
}
public struct ToolbarRole: Sendable { public static var automatic: Self { fatalError() }; public static var navigationStack: Self { fatalError() }; public static var editor: Self { fatalError() } }

// ---- Search / swipe / files ----
public struct SearchFieldPlacement: Sendable {
    public static var automatic: SearchFieldPlacement { fatalError() }
    #if !WATCH_STUB
    public static var toolbar: SearchFieldPlacement { fatalError() }
    public static var sidebar: SearchFieldPlacement { fatalError() }
    public static var navigationBarDrawer: SearchFieldPlacement { fatalError() }
    public static func navigationBarDrawer(displayMode: NavigationBarDrawerDisplayMode) -> SearchFieldPlacement { fatalError() }
    public struct NavigationBarDrawerDisplayMode: Sendable { public static var automatic: Self { fatalError() }; public static var always: Self { fatalError() } }
    #endif
}
#if !WATCH_STUB
public struct FileDocumentReadConfiguration { public let contentType: UTType; public let file: FileWrapper }
public struct FileDocumentWriteConfiguration { public let contentType: UTType; public let existingFile: FileWrapper? }
public protocol FileDocument: Sendable {
    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }
    init(configuration: ReadConfiguration) throws
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration
}
extension FileDocument { public static var writableContentTypes: [UTType] { readableContentTypes } }
#endif

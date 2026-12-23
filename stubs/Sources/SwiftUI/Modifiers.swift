import Foundation
import UniformTypeIdentifiers

extension View {
    // layout
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { _M() }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { _M() }
    public func padding(_ insets: EdgeInsets) -> some View { _M() }
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _M() }
    public func padding(_ length: CGFloat) -> some View { _M() }
    public func offset(_ offset: CGSize) -> some View { _M() }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _M() }
    public func position(_ position: CGPoint) -> some View { _M() }
    public func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { _M() }
    public func fixedSize() -> some View { _M() }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _M() }
    public func layoutPriority(_ value: Double) -> some View { _M() }
    public func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View { _M() }
    public func aspectRatio(_ aspectRatio: CGSize, contentMode: ContentMode) -> some View { _M() }
    public func scaledToFit() -> some View { _M() }
    public func scaledToFill() -> some View { _M() }
    public func zIndex(_ value: Double) -> some View { _M() }
    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _M() }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { _M() }
    public func safeAreaInset<V: View>(edge: HorizontalEdge, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { _M() }
    public func safeAreaPadding(_ insets: EdgeInsets) -> some View { _M() }
    public func safeAreaPadding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _M() }
    public func safeAreaPadding(_ length: CGFloat) -> some View { _M() }
    public func containerRelativeFrame(_ axes: Axis.Set, alignment: Alignment = .center) -> some View { _M() }
    public func containerRelativeFrame(_ axes: Axis.Set, count: Int, span: Int = 1, spacing: CGFloat, alignment: Alignment = .center) -> some View { _M() }
    public func containerRelativeFrame(_ axes: Axis.Set, alignment: Alignment = .center, _ length: @escaping (CGFloat, Axis) -> CGFloat) -> some View { _M() }
    public func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { _M() }
    public func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View { _M() }
    public func coordinateSpace<T: Hashable>(name: T) -> some View { _M() }
    public func coordinateSpace(_ name: NamedCoordinateSpace) -> some View { _M() }
    public func gridCellColumns(_ count: Int) -> some View { _M() }
    public func gridCellAnchor(_ anchor: UnitPoint) -> some View { _M() }
    public func gridColumnAlignment(_ guide: HorizontalAlignment) -> some View { _M() }
    public func gridCellUnsizedAxes(_ axes: Axis.Set) -> some View { _M() }
    public func layoutValue<K: LayoutValueKey>(key: K.Type, value: K.Value) -> some View { _M() }
    // drawing
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _M() }
    public func background(ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _M() }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _M() }
    public func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _M() }
    public func background<T: Shape>(in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _M() }
    @_disfavoredOverload public func background<V: View>(_ background: V, alignment: Alignment = .center) -> some View { _M() }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _M() }
    public func overlay<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _M() }
    public func overlay<S: ShapeStyle, T: Shape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _M() }
    @_disfavoredOverload public func overlay<V: View>(_ overlay: V, alignment: Alignment = .center) -> some View { _M() }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View { _M() }
    public func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> some View { _M() }
    public func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle, S3: ShapeStyle>(_ primary: S1, _ secondary: S2, _ tertiary: S3) -> some View { _M() }
    public func foregroundColor(_ color: Color?) -> some View { _M() }
    public func tint<S: ShapeStyle>(_ tint: S?) -> some View { _M() }
    public func tint(_ tint: Color?) -> some View { _M() }
    public func accentColor(_ accentColor: Color?) -> some View { _M() }
    public func opacity(_ opacity: Double) -> some View { _M() }
    public func shadow(color: Color = Color(.sRGB, white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { _M() }
    public func blur(radius: CGFloat, opaque: Bool = false) -> some View { _M() }
    public func brightness(_ amount: Double) -> some View { _M() }
    public func saturation(_ amount: Double) -> some View { _M() }
    public func grayscale(_ amount: Double) -> some View { _M() }
    public func scaleEffect(_ scale: CGSize, anchor: UnitPoint = .center) -> some View { _M() }
    public func scaleEffect(_ s: CGFloat, anchor: UnitPoint = .center) -> some View { _M() }
    public func scaleEffect(x: CGFloat = 1.0, y: CGFloat = 1.0, anchor: UnitPoint = .center) -> some View { _M() }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _M() }
    public func cornerRadius(_ radius: CGFloat, antialiased: Bool = true) -> some View { _M() }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View { _M() }
    public func clipped(antialiased: Bool = false) -> some View { _M() }
    public func mask<Mask: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View { _M() }
    public func border<S: ShapeStyle>(_ content: S, width: CGFloat = 1) -> some View { _M() }
    public func compositingGroup() -> some View { _M() }
    public func drawingGroup(opaque: Bool = false) -> some View { _M() }
    public func blendMode(_ blendMode: BlendMode) -> some View { _M() }
    public func containerShape<T: InsettableShape>(_ shape: T) -> some View { _M() }
    public func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { _M() }
    public func contentShape<S: Shape>(_ kind: ContentShapeKinds, _ shape: S, eoFill: Bool = false) -> some View { _M() }
    public func hidden() -> some View { _M() }
    public func redacted(reason: RedactionReasons) -> some View { _M() }
    public func unredacted() -> some View { _M() }
    public func privacySensitive(_ sensitive: Bool = true) -> some View { _M() }
    public func invalidatableContent(_ invalidatable: Bool = true) -> some View { _M() }
    public func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _M() }
    public func colorScheme(_ colorScheme: ColorScheme) -> some View { _M() }
    public func containerBackground<S: ShapeStyle>(_ style: S, for container: ContainerBackgroundPlacement) -> some View { _M() }
    public func containerBackground<V: View>(for container: ContainerBackgroundPlacement, alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _M() }
    // text
    public func font(_ font: Font?) -> some View { _M() }
    public func fontWeight(_ weight: Font.Weight?) -> some View { _M() }
    public func fontWidth(_ width: Font.Width?) -> some View { _M() }
    public func fontDesign(_ design: Font.Design?) -> some View { _M() }
    public func bold(_ isActive: Bool = true) -> some View { _M() }
    public func italic(_ isActive: Bool = true) -> some View { _M() }
    public func monospacedDigit() -> some View { _M() }
    public func monospaced(_ isActive: Bool = true) -> some View { _M() }
    public func strikethrough(_ isActive: Bool = true, color: Color? = nil) -> some View { _M() }
    public func underline(_ isActive: Bool = true, color: Color? = nil) -> some View { _M() }
    public func kerning(_ kerning: CGFloat) -> some View { _M() }
    public func tracking(_ tracking: CGFloat) -> some View { _M() }
    public func lineLimit(_ number: Int?) -> some View { _M() }
    public func lineLimit(_ limit: PartialRangeFrom<Int>) -> some View { _M() }
    public func lineLimit(_ limit: PartialRangeThrough<Int>) -> some View { _M() }
    public func lineLimit(_ limit: ClosedRange<Int>) -> some View { _M() }
    public func lineLimit(_ limit: Int, reservesSpace: Bool) -> some View { _M() }
    public func lineSpacing(_ lineSpacing: CGFloat) -> some View { _M() }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _M() }
    public func truncationMode(_ mode: Text.TruncationMode) -> some View { _M() }
    public func minimumScaleFactor(_ factor: CGFloat) -> some View { _M() }
    public func allowsTightening(_ flag: Bool) -> some View { _M() }
    public func textCase(_ textCase: Text.Case?) -> some View { _M() }
    public func textSelection<S: TextSelectability>(_ selectability: S) -> some View { _M() }
    public func dynamicTypeSize(_ size: DynamicTypeSize) -> some View { _M() }
    public func dynamicTypeSize<T: RangeExpression>(_ range: T) -> some View where T.Bound == DynamicTypeSize { _M() }
    public func imageScale(_ scale: Image.Scale) -> some View { _M() }
    public func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> some View { _M() }
    public func symbolVariant(_ variant: SymbolVariants) -> some View { _M() }
    public func headerProminence(_ prominence: Prominence) -> some View { _M() }
    // identity, env, data
    public func id<ID: Hashable>(_ id: ID) -> some View { _M() }
    public func tag<V: Hashable>(_ tag: V, includeOptional: Bool = true) -> some View { _M() }
    public func equatable() -> some View where Self: Equatable { _M() }
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _M() }
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some View { _M() }
    public func transformEnvironment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, transform: @escaping (inout V) -> Void) -> some View { _M() }
    public func preference<K: PreferenceKey>(key: K.Type = K.self, value: K.Value) -> some View { _M() }
    @preconcurrency public func onPreferenceChange<K: PreferenceKey>(_ key: K.Type = K.self, perform action: @escaping @Sendable (K.Value) -> Void) -> some View where K.Value: Equatable { _M() }
    public func disabled(_ disabled: Bool) -> some View { _M() }
    public func allowsHitTesting(_ enabled: Bool) -> some View { _M() }
    public func defaultAppStorage(_ store: UserDefaults) -> some View { _M() }
    // lifecycle
    public func onAppear(perform action: (() -> Void)? = nil) -> some View { _M() }
    public func onDisappear(perform action: (() -> Void)? = nil) -> some View { _M() }
    public func task(priority: TaskPriority = .userInitiated, @_inheritActorContext _ action: @escaping @Sendable () async -> Void) -> some View { _M() }
    public func task<T: Equatable>(id value: T, priority: TaskPriority = .userInitiated, @_inheritActorContext _ action: @escaping @Sendable () async -> Void) -> some View { _M() }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View { _M() }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void) -> some View { _M() }
    public func onChange<V: Equatable>(of value: V, perform action: @escaping (_ newValue: V) -> Void) -> some View { _M() }
    public func onOpenURL(perform action: @escaping (URL) -> ()) -> some View { _M() }
    @preconcurrency public func onGeometryChange<T: Equatable & Sendable>(for type: T.Type, of transform: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (_ newValue: T) -> Void) -> some View { _M() }
    @preconcurrency public func onGeometryChange<T: Equatable & Sendable>(for type: T.Type, of transform: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (_ oldValue: T, _ newValue: T) -> Void) -> some View { _M() }
    // gestures, focus, feedback
    public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View { _M() }
    public func onTapGesture(count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local, perform action: @escaping (CGPoint) -> Void) -> some View { _M() }
    public func onLongPressGesture(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, perform action: @escaping () -> Void, onPressingChanged: ((Bool) -> Void)? = nil) -> some View { _M() }
    public func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _M() }
    public func highPriorityGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _M() }
    public func simultaneousGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _M() }
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View { _M() }
    public func focused<Value: Hashable>(_ binding: FocusState<Value>.Binding, equals value: Value) -> some View { _M() }
    public func focusable(_ isFocusable: Bool = true) -> some View { _M() }
    public func defaultFocus<V: Hashable>(_ binding: FocusState<V>.Binding, _ value: V) -> some View { _M() }
    public func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View { _M() }
    public func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T, condition: @escaping (_ oldValue: T, _ newValue: T) -> Bool) -> some View { _M() }
    public func sensoryFeedback<T: Equatable>(trigger: T, _ feedback: @escaping (_ oldValue: T, _ newValue: T) -> SensoryFeedback?) -> some View { _M() }
    public func sensoryFeedback<T: Equatable>(trigger: T, _ feedback: @escaping () -> SensoryFeedback?) -> some View { _M() }
    // animation
    public func animation<V: Equatable>(_ animation: Animation?, value: V) -> some View { _M() }
    public func transaction(_ transform: @escaping (inout Transaction) -> Void) -> some View { _M() }
    public func transition(_ t: AnyTransition) -> some View { _M() }
    public func contentTransition(_ transition: ContentTransition) -> some View { _M() }
    public func matchedGeometryEffect<ID: Hashable>(id: ID, in namespace: Namespace.ID, properties: MatchedGeometryProperties = .frame, anchor: UnitPoint = .center, isSource: Bool = true) -> some View { _M() }
    public func symbolEffect<T: IndefiniteSymbolEffect & SymbolEffect>(_ effect: T, options: SymbolEffectOptions = .default, isActive: Bool = true) -> some View { _M() }
    public func symbolEffect<T: DiscreteSymbolEffect & SymbolEffect, U: Equatable>(_ effect: T, options: SymbolEffectOptions = .default, value: U) -> some View { _M() }
    public func phaseAnimator<Phase: Equatable, V: View>(_ phases: some Sequence<Phase>, @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> V, animation: @escaping (Phase) -> Animation? = { _ in .default }) -> some View { _M() }
    public func phaseAnimator<Phase: Equatable, V: View>(_ phases: some Sequence<Phase>, trigger: some Equatable, @ViewBuilder content: @escaping (PlaceholderContentView<Self>, Phase) -> V, animation: @escaping (Phase) -> Animation? = { _ in .default }) -> some View { _M() }
    // controls
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View { _M() }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View { _M() }
    public func buttonBorderShape(_ shape: ButtonBorderShape) -> some View { _M() }
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View { _M() }
    public func controlSize(_ controlSize: ControlSize) -> some View { _M() }
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View { _M() }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View { _M() }
    public func labelsHidden() -> some View { _M() }
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View { _M() }
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View { _M() }
    public func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View { _M() }
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View { _M() }
    public func gaugeStyle<S: GaugeStyle>(_ style: S) -> some View { _M() }
    public func formStyle<S: FormStyle>(_ style: S) -> some View { _M() }
    public func onSubmit(of triggers: SubmitTriggers = .text, _ action: @escaping (() -> Void)) -> some View { _M() }
    public func submitLabel(_ submitLabel: SubmitLabel) -> some View { _M() }
    public func submitScope(_ isBlocking: Bool = true) -> some View { _M() }
    public func autocorrectionDisabled(_ disable: Bool = true) -> some View { _M() }
    public func textInputAutocapitalization(_ autocapitalization: TextInputAutocapitalization?) -> some View { _M() }
    // list & scroll
    public func listStyle<S: ListStyle>(_ style: S) -> some View { _M() }
    public func listRowBackground<V: View>(_ view: V?) -> some View { _M() }
    public func listRowInsets(_ insets: EdgeInsets?) -> some View { _M() }
    public func listItemTint(_ tint: Color?) -> some View { _M() }
    public func listSectionSpacing(_ spacing: ListSectionSpacing) -> some View { _M() }
    public func listSectionSpacing(_ spacing: CGFloat) -> some View { _M() }
    public func listRowSpacing(_ spacing: CGFloat?) -> some View { _M() }
    #if !WATCH_STUB
    public func badge(_ count: Int) -> some View { _M() }
    #endif
    #if !WATCH_STUB
    public func badge(_ label: Text?) -> some View { _M() }
    #endif
    public func scrollContentBackground(_ visibility: Visibility) -> some View { _M() }
    public func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { _M() }
    public func scrollDisabled(_ disabled: Bool) -> some View { _M() }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { _M() }
    public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View { _M() }
    public func scrollClipDisabled(_ disabled: Bool = true) -> some View { _M() }
    public func scrollTargetBehavior(_ behavior: some ScrollTargetBehavior) -> some View { _M() }
    public func scrollTargetLayout(isEnabled: Bool = true) -> some View { _M() }
    public func scrollPosition(id: Binding<(some Hashable)?>, anchor: UnitPoint? = nil) -> some View { _M() }
    public func scrollPosition(initialAnchor: UnitPoint?) -> some View { _M() }
    public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View { _M() }
    public func contentMargins(_ edges: Edge.Set = .all, _ insets: EdgeInsets, for placement: ContentMarginPlacement = .automatic) -> some View { _M() }
    public func contentMargins(_ edges: Edge.Set = .all, _ length: CGFloat?, for placement: ContentMarginPlacement = .automatic) -> some View { _M() }
    public func contentMargins(_ length: CGFloat, for placement: ContentMarginPlacement = .automatic) -> some View { _M() }
    @preconcurrency public func refreshable(action: @escaping @Sendable () async -> Void) -> some View { _M() }
    public func swipeActions<T: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> T) -> some View { _M() }
    public func deleteDisabled(_ isDisabled: Bool) -> some View { _M() }
    public func moveDisabled(_ isDisabled: Bool) -> some View { _M() }
    public func selectionDisabled(_ isDisabled: Bool = true) -> some View { _M() }
    // navigation & tabs
    public func navigationTitle(_ title: Text) -> some View { _M() }
    public func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { _M() }
    @_disfavoredOverload public func navigationTitle<S: StringProtocol>(_ title: S) -> some View { _M() }
    #if !WATCH_STUB
    public func navigationTitle(_ title: Binding<String>) -> some View { _M() }
    #endif
    public func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> some View { _M() }
    public func toolbarTitleDisplayMode(_ mode: ToolbarTitleDisplayMode) -> some View { _M() }
    public func navigationBarBackButtonHidden(_ hidesBackButton: Bool = true) -> some View { _M() }
    public func navigationDestination<D: Hashable, C: View>(for data: D.Type, @ViewBuilder destination: @escaping (D) -> C) -> some View { _M() }
    public func navigationDestination<V: View>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V) -> some View { _M() }
    public func navigationDestination<D: Hashable, C: View>(item: Binding<Optional<D>>, @ViewBuilder destination: @escaping (D) -> C) -> some View { _M() }
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View { _M() }
    public func tabViewStyle<S: TabViewStyle>(_ style: S) -> some View { _M() }
    // toolbar
    public func toolbar<Content: View>(@ViewBuilder content: () -> Content) -> some View { _M() }
    public func toolbar<Content: ToolbarContent>(@ToolbarContentBuilder content: () -> Content) -> some View { _M() }
    public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _M() }
    public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View { _M() }
    public func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _M() }
    public func toolbarColorScheme(_ colorScheme: ColorScheme?, for bars: ToolbarPlacement...) -> some View { _M() }
    public func toolbarRole(_ role: ToolbarRole) -> some View { _M() }
    #if !WATCH_STUB
    public func toolbarTitleMenu<C: View>(@ViewBuilder content: () -> C) -> some View { _M() }
    #endif
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil) -> some View { _M() }
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { _M() }
    @_disfavoredOverload public func searchable<S: StringProtocol>(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: S) -> some View { _M() }
    public func searchable(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil) -> some View { _M() }
    public func searchable(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { _M() }
    // presentation
    public func sheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View { _M() }
    public func sheet<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View { _M() }
    public func fullScreenCover<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View { _M() }
    public func fullScreenCover<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View { _M() }
    public func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View { _M() }
    public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _M() }
    public func presentationDetents(_ detents: Set<PresentationDetent>, selection: Binding<PresentationDetent>) -> some View { _M() }
    public func presentationDragIndicator(_ visibility: Visibility) -> some View { _M() }
    public func presentationCornerRadius(_ cornerRadius: CGFloat?) -> some View { _M() }
    public func presentationBackground<S: ShapeStyle>(_ style: S) -> some View { _M() }
    public func presentationBackgroundInteraction(_ interaction: PresentationBackgroundInteraction) -> some View { _M() }
    public func presentationContentInteraction(_ behavior: PresentationContentInteraction) -> some View { _M() }
    public func presentationCompactAdaptation(_ adaptation: PresentationAdaptation) -> some View { _M() }
    // accessibility
    public func accessibilityLabel(_ label: Text) -> some View { _M() }
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> some View { _M() }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View { _M() }
    public func accessibilityValue(_ valueDescription: Text) -> some View { _M() }
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> some View { _M() }
    @_disfavoredOverload public func accessibilityValue<S: StringProtocol>(_ value: S) -> some View { _M() }
    public func accessibilityHint(_ hint: Text) -> some View { _M() }
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> some View { _M() }
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View { _M() }
    public func accessibilityInputLabels(_ inputLabels: [Text]) -> some View { _M() }
    public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey]) -> some View { _M() }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> some View { _M() }
    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> some View { _M() }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _M() }
    public func accessibilityHidden(_ hidden: Bool) -> some View { _M() }
    public func accessibilityIdentifier(_ identifier: String) -> some View { _M() }
    public func accessibilitySortPriority(_ sortPriority: Double) -> some View { _M() }
    public func accessibilityAction(_ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void) -> some View { _M() }
    public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void) -> some View { _M() }
    public func accessibilityAction(named nameKey: LocalizedStringKey, _ handler: @escaping () -> Void) -> some View { _M() }
    @_disfavoredOverload public func accessibilityAction<S: StringProtocol>(named name: S, _ handler: @escaping () -> Void) -> some View { _M() }
    public func accessibilityActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View { _M() }
    public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { _M() }
    public func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View { _M() }
    public func accessibilityChildren<V: View>(@ViewBuilder children: () -> V) -> some View { _M() }
    #if !WATCH_STUB
    public func accessibilityShowsLargeContentViewer<V: View>(@ViewBuilder _ largeContentView: () -> V) -> some View { _M() }
    #endif
    #if !WATCH_STUB
    public func accessibilityShowsLargeContentViewer() -> some View { _M() }
    #endif
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> some View { _M() }
}
extension View {
    public func alert<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _M() }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View>(_ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _M() }
    public func alert<A: View>(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _M() }
    public func alert<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _M() }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, M: View>(_ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _M() }
    public func alert<A: View, M: View>(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _M() }
    public func alert<A: View, T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A) -> some View { _M() }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, T>(_ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A) -> some View { _M() }
    public func alert<A: View, M: View, T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> some View { _M() }
    @_disfavoredOverload public func alert<S: StringProtocol, A: View, M: View, T>(_ title: S, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> some View { _M() }
    public func alert<E: LocalizedError, A: View>(isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: () -> A) -> some View { _M() }
    public func alert<E: LocalizedError, A: View, M: View>(isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: (E) -> A, @ViewBuilder message: (E) -> M) -> some View { _M() }
    public func confirmationDialog<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _M() }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _M() }
    public func confirmationDialog<A: View>(_ title: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _M() }
    public func confirmationDialog<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _M() }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, M: View>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { _M() }
    public func confirmationDialog<A: View, T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A) -> some View { _M() }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, T>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A) -> some View { _M() }
    public func confirmationDialog<A: View, M: View, T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> some View { _M() }
    @_disfavoredOverload public func confirmationDialog<S: StringProtocol, A: View, M: View, T>(_ title: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> some View { _M() }
}
#if !WATCH_STUB
extension View {
    public func popover<Content: View>(isPresented: Binding<Bool>, attachmentAnchor: PopoverAttachmentAnchor = .point(.top), arrowEdge: Edge = .top, @ViewBuilder content: @escaping () -> Content) -> some View { _M() }
    public func popover<Item: Identifiable, Content: View>(item: Binding<Item?>, attachmentAnchor: PopoverAttachmentAnchor = .point(.top), arrowEdge: Edge = .top, @ViewBuilder content: @escaping (Item) -> Content) -> some View { _M() }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some View { _M() }
    public func contextMenu<M: View, P: View>(@ViewBuilder menuItems: () -> M, @ViewBuilder preview: () -> P) -> some View { _M() }
    public func menuStyle<S: MenuStyle>(_ style: S) -> some View { _M() }
    public func menuOrder(_ order: MenuOrder) -> some View { _M() }
    public func menuActionDismissBehavior(_ behavior: MenuActionDismissBehavior) -> some View { _M() }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void) -> some View { _M() }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool, onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void) -> some View { _M() }
    public func fileExporter<D: FileDocument>(isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil, onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void) -> some View { _M() }
    public func fileMover(isPresented: Binding<Bool>, file: URL?, onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _M() }
    public func keyboardType(_ type: UIKeyboardType) -> some View { _M() }
    public func textContentType(_ textContentType: UITextContentType?) -> some View { _M() }
    public func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View { _M() }
    public func listRowSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> some View { _M() }
    public func listSectionSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View { _M() }
    public func indexViewStyle(_ style: PageIndexViewStyle) -> some View { _M() }
    public func statusBarHidden(_ hidden: Bool = true) -> some View { _M() }
    public func persistentSystemOverlays(_ visibility: Visibility) -> some View { _M() }
    public func defersSystemGestures(on edges: Edge.Set) -> some View { _M() }
    public func onDrag(_ data: @escaping () -> NSItemProvider) -> some View { _M() }
    public func hoverEffect(_ effect: HoverEffect = .automatic) -> some View { _M() }
    public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some View { _M() }
}
#else
extension View {
    public func digitalCrownRotation<V: BinaryFloatingPoint>(_ binding: Binding<V>) -> some View where V.Stride: BinaryFloatingPoint { _M() }
    public func digitalCrownRotation<V: BinaryFloatingPoint>(_ binding: Binding<V>, from minValue: V, through maxValue: V, by stride: V.Stride? = nil, sensitivity: DigitalCrownRotationalSensitivity = .high, isContinuous: Bool = false, isHapticFeedbackEnabled: Bool = true) -> some View where V.Stride: BinaryFloatingPoint { _M() }
    public func digitalCrownRotation<V: BinaryFloatingPoint>(_ binding: Binding<V>, from minValue: V, through maxValue: V, by stride: V.Stride? = nil, sensitivity: DigitalCrownRotationalSensitivity = .high, isContinuous: Bool = false, isHapticFeedbackEnabled: Bool = true, onChange: @escaping (DigitalCrownEvent) -> Void = { _ in }, onIdle: @escaping () -> Void = { }) -> some View where V.Stride: BinaryFloatingPoint { _M() }
    public func digitalCrownRotation<V: BinaryFloatingPoint>(detent: Binding<V>, from minValue: V, through maxValue: V, by stride: V.Stride, sensitivity: DigitalCrownRotationalSensitivity = .high, isContinuous: Bool = false, isHapticFeedbackEnabled: Bool = true, onChange: @escaping (DigitalCrownEvent) -> Void = { _ in }, onIdle: @escaping () -> Void = { }) -> some View where V.Stride: BinaryFloatingPoint { _M() }
    public func digitalCrownAccessory(_ visibility: Visibility) -> some View { _M() }
    public func digitalCrownAccessory<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View { _M() }
}
#endif

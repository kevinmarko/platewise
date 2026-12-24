#if !WATCH_STUB
@MainActor public final class ImageRenderer<Content: View> {
    public init(content view: Content) { fatalError() }
    public var scale: CGFloat { get { fatalError() } set {} }
    public var isOpaque: Bool { get { fatalError() } set {} }
    public var uiImage: UIImage? { fatalError() }
}
#endif

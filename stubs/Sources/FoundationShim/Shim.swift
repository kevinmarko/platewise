// Apple Foundation / CoreFoundation pieces that swift-corelibs-foundation lacks.
@_exported import Foundation

public struct LocalizedStringResource: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable, Hashable {
    public init(stringLiteral value: String) { fatalError() }
    public init(_ keyAndValue: String.LocalizationValue, table: String? = nil, comment: StaticString? = nil) { fatalError() }
}
extension String {
    public struct LocalizationValue: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable, Hashable {
        public init(stringLiteral value: String) { fatalError() }
        public init(_ value: String) { fatalError() }
    }
    public init(localized: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) { fatalError() }
    public init(localized: LocalizedStringResource) { fatalError() }
}
public func NSLocalizedString(_ key: String, tableName: String? = nil, bundle: Bundle = .main, value: String = "", comment: String) -> String { fatalError() }

public struct CGVector: Sendable, Hashable {
    public var dx: CGFloat, dy: CGFloat
    public init(dx: CGFloat, dy: CGFloat) { fatalError() }
    public init() { fatalError() }
    public static var zero: CGVector { fatalError() }
}
public struct CGAffineTransform: Sendable, Hashable {
    public static var identity: CGAffineTransform { fatalError() }
    public init(translationX tx: CGFloat, y ty: CGFloat) { fatalError() }
    public init(scaleX sx: CGFloat, y sy: CGFloat) { fatalError() }
    public init(rotationAngle angle: CGFloat) { fatalError() }
    public func translatedBy(x tx: CGFloat, y ty: CGFloat) -> CGAffineTransform { fatalError() }
    public func scaledBy(x sx: CGFloat, y sy: CGFloat) -> CGAffineTransform { fatalError() }
    public func rotated(by angle: CGFloat) -> CGAffineTransform { fatalError() }
    public func concatenating(_ t2: CGAffineTransform) -> CGAffineTransform { fatalError() }
}
open class DateComponentsFormatter: Formatter {
    public enum UnitsStyle: Int, Sendable { case positional, abbreviated, short, full, spellOut, brief }
    public struct ZeroFormattingBehavior: OptionSet, Sendable {
        public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
        public static let pad = ZeroFormattingBehavior(rawValue: 1), dropLeading = ZeroFormattingBehavior(rawValue: 2), dropAll = ZeroFormattingBehavior(rawValue: 4)
    }
    open var unitsStyle: UnitsStyle { get { fatalError() } set {} }
    open var allowedUnits: NSCalendar.Unit { get { fatalError() } set {} }
    open var zeroFormattingBehavior: ZeroFormattingBehavior { get { fatalError() } set {} }
    open var maximumUnitCount: Int { get { fatalError() } set {} }
    open func string(from ti: TimeInterval) -> String? { fatalError() }
    open func string(from startDate: Date, to endDate: Date) -> String? { fatalError() }
}
open class RelativeDateTimeFormatter: Formatter {
    public enum UnitsStyle: Int, Sendable { case full, spellOut, short, abbreviated }
    public enum DateTimeStyle: Int, Sendable { case numeric, named }
    open var unitsStyle: UnitsStyle { get { fatalError() } set {} }
    open var dateTimeStyle: DateTimeStyle { get { fatalError() } set {} }
    open func localizedString(for date: Date, relativeTo referenceDate: Date) -> String { fatalError() }
}
open class FileWrapper: NSObject {
    public init(regularFileWithContents contents: Data) { fatalError() }
    open var regularFileContents: Data? { fatalError() }
}
open class NSItemProvider: NSObject {
    public convenience init?(contentsOf fileURL: URL!) { fatalError() }
}
extension URL {
    public static var documentsDirectory: URL { fatalError() }
    public static var applicationSupportDirectory: URL { fatalError() }
    public static var cachesDirectory: URL { fatalError() }
    public func startAccessingSecurityScopedResource() -> Bool { fatalError() }
    public func stopAccessingSecurityScopedResource() { fatalError() }
}
extension FileManager { public func containerURL(forSecurityApplicationGroupIdentifier groupIdentifier: String) -> URL? { fatalError() } }
extension ProcessInfo { public var isLowPowerModeEnabled: Bool { fatalError() } }
extension NSData {
    public enum CompressionAlgorithm: Int, Sendable { case lzfse, lz4, lzma, zlib }
    public func compressed(using algorithm: CompressionAlgorithm) throws -> NSData { fatalError() }
    public func decompressed(using algorithm: CompressionAlgorithm) throws -> NSData { fatalError() }
}

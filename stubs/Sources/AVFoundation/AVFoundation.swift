@_exported import Foundation
public final class AVAudioSession: NSObject, @unchecked Sendable {
    public struct Category: Hashable, Sendable { public static let ambient = Category(), soloAmbient = Category(), playback = Category() }
    public struct Mode: Hashable, Sendable { public static let `default` = Mode(), spokenAudio = Mode() }
    public struct CategoryOptions: OptionSet, Sendable {
        public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
        public static var mixWithOthers: CategoryOptions { fatalError() }
        public static var duckOthers: CategoryOptions { fatalError() }
    }
    public struct SetActiveOptions: OptionSet, Sendable {
        public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
        public static var notifyOthersOnDeactivation: SetActiveOptions { fatalError() }
    }
    public static func sharedInstance() -> AVAudioSession { fatalError() }
    public func setCategory(_ category: Category) throws { fatalError() }
    public func setCategory(_ category: Category, mode: Mode, options: CategoryOptions = []) throws { fatalError() }
    public func setActive(_ active: Bool, options: SetActiveOptions = []) throws { fatalError() }
}
open class AVAudioPlayer: NSObject {
    public init(contentsOf url: URL) throws { fatalError() }
    public init(data: Data) throws { fatalError() }
    @discardableResult open func play() -> Bool { fatalError() }
    open func stop() { fatalError() }
    @discardableResult open func prepareToPlay() -> Bool { fatalError() }
    open var volume: Float { get { fatalError() } set {} }
}
open class AVSpeechUtterance: NSObject { public init(string: String) { fatalError() } }
open class AVSpeechSynthesizer: NSObject { open func speak(_ utterance: AVSpeechUtterance) { fatalError() } }

@_exported import Foundation
public final class AVAudioSession: NSObject, @unchecked Sendable {
    public struct Category: Hashable, Sendable { public static let ambient = Category(), soloAmbient = Category(), playback = Category() }
    public struct Mode: Hashable, Sendable { public static let `default` = Mode(), spokenAudio = Mode(), voicePrompt = Mode() }
    public struct CategoryOptions: OptionSet, Sendable {
        public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }
        public static var mixWithOthers: CategoryOptions { fatalError() }
        public static var duckOthers: CategoryOptions { fatalError() }
        public static var interruptSpokenAudioAndMixWithOthers: CategoryOptions { fatalError() }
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
open class AVSpeechSynthesisVoice: NSObject {
    public init?(language languageCode: String?) { fatalError() }
    open class func currentLanguageCode() -> String { fatalError() }
}
open class AVSpeechUtterance: NSObject {
    public init(string: String) { fatalError() }
    open var voice: AVSpeechSynthesisVoice? { get { fatalError() } set {} }
    open var postUtteranceDelay: TimeInterval { get { fatalError() } set {} }
}
public enum AVSpeechBoundary: Int, Sendable { case immediate, word }
public protocol AVSpeechSynthesizerDelegate: NSObjectProtocol, Sendable {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance)
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance)
}
extension AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {}
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {}
}
open class AVSpeechSynthesizer: NSObject {
    public override init() { fatalError() }
    open weak var delegate: (any AVSpeechSynthesizerDelegate)?
    open var isSpeaking: Bool { fatalError() }
    open func speak(_ utterance: AVSpeechUtterance) { fatalError() }
    @discardableResult open func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool { fatalError() }
    @discardableResult open func pauseSpeaking(at boundary: AVSpeechBoundary) -> Bool { fatalError() }
    @discardableResult open func continueSpeaking() -> Bool { fatalError() }
}

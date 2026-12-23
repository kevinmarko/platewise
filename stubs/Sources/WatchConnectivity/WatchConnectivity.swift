@_exported import Foundation

public enum WCSessionActivationState: Int, Sendable { case notActivated, inactive, activated }
public protocol WCSessionDelegate: NSObjectProtocol {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?)
    #if !WATCH_STUB
    func sessionDidBecomeInactive(_ session: WCSession)
    func sessionDidDeactivate(_ session: WCSession)
    func sessionWatchStateDidChange(_ session: WCSession)
    #else
    func sessionCompanionAppInstalledDidChange(_ session: WCSession)
    #endif
    func sessionReachabilityDidChange(_ session: WCSession)
    func session(_ session: WCSession, didReceiveMessage message: [String: Any])
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void)
    func session(_ session: WCSession, didReceiveMessageData messageData: Data)
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any])
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any])
    func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: (any Error)?)
    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?)
    func session(_ session: WCSession, didReceive file: WCSessionFile)
}
extension WCSessionDelegate {
    #if !WATCH_STUB
    public func sessionWatchStateDidChange(_ session: WCSession) {}
    #else
    public func sessionCompanionAppInstalledDidChange(_ session: WCSession) {}
    #endif
    public func sessionReachabilityDidChange(_ session: WCSession) {}
    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {}
    public func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {}
    public func session(_ session: WCSession, didReceiveMessageData messageData: Data) {}
    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {}
    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {}
    public func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: (any Error)?) {}
    public func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: (any Error)?) {}
    public func session(_ session: WCSession, didReceive file: WCSessionFile) {}
}
open class WCSessionUserInfoTransfer: NSObject { open var userInfo: [String: Any] { fatalError() }; open var isTransferring: Bool { fatalError() }; open func cancel() { fatalError() } }
open class WCSessionFileTransfer: NSObject { open var file: WCSessionFile { fatalError() }; open var isTransferring: Bool { fatalError() }; open var progress: Progress { fatalError() }; open func cancel() { fatalError() } }
open class WCSessionFile: NSObject { open var fileURL: URL { fatalError() }; open var metadata: [String: Any]? { fatalError() } }
open class WCSession: NSObject, @unchecked Sendable {
    open class func isSupported() -> Bool { fatalError() }
    open class var `default`: WCSession { fatalError() }
    open weak var delegate: (any WCSessionDelegate)?
    open func activate() { fatalError() }
    open var activationState: WCSessionActivationState { fatalError() }
    open var isReachable: Bool { fatalError() }
    open var hasContentPending: Bool { fatalError() }
    #if !WATCH_STUB
    open var isPaired: Bool { fatalError() }
    open var isWatchAppInstalled: Bool { fatalError() }
    open var isComplicationEnabled: Bool { fatalError() }
    open func transferCurrentComplicationUserInfo(_ userInfo: [String: Any] = [:]) -> WCSessionUserInfoTransfer { fatalError() }
    #else
    open var isCompanionAppInstalled: Bool { fatalError() }
    open var iOSDeviceNeedsUnlockAfterRebootForReachability: Bool { fatalError() }
    #endif
    open func sendMessage(_ message: [String: Any], replyHandler: (([String: Any]) -> Void)?, errorHandler: ((any Error) -> Void)? = nil) { fatalError() }
    open func sendMessageData(_ data: Data, replyHandler: ((Data) -> Void)?, errorHandler: ((any Error) -> Void)? = nil) { fatalError() }
    open var applicationContext: [String: Any] { fatalError() }
    open var receivedApplicationContext: [String: Any] { fatalError() }
    open func updateApplicationContext(_ applicationContext: [String: Any]) throws { fatalError() }
    @discardableResult open func transferUserInfo(_ userInfo: [String: Any] = [:]) -> WCSessionUserInfoTransfer { fatalError() }
    open var outstandingUserInfoTransfers: [WCSessionUserInfoTransfer] { fatalError() }
    open var outstandingFileTransfers: [WCSessionFileTransfer] { fatalError() }
    @discardableResult open func transferFile(_ file: URL, metadata: [String: Any]?) -> WCSessionFileTransfer { fatalError() }
}

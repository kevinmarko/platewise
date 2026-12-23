public typealias SystemSoundID = UInt32
public let kSystemSoundID_Vibrate: SystemSoundID = 4095
public func AudioServicesPlaySystemSound(_ inSystemSoundID: SystemSoundID) { fatalError() }
public func AudioServicesPlayAlertSound(_ inSystemSoundID: SystemSoundID) { fatalError() }

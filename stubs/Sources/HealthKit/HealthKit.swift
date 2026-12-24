@_exported import Foundation

public let HKMetadataKeyWorkoutBrandName: String = ""
public let HKMetadataKeyExternalUUID: String = ""
public let HKMetadataKeyIndoorWorkout: String = ""
public let HKMetadataKeySyncIdentifier: String = ""
public let HKMetadataKeySyncVersion: String = ""
public let HKMetadataKeyWasUserEntered: String = ""
public let HKMetadataKeyTimeZone: String = ""

public struct HKError: Error { public enum Code: Int, Sendable { case errorHealthDataUnavailable = 1, errorHealthDataRestricted, errorInvalidArgument, errorAuthorizationDenied, errorAuthorizationNotDetermined, errorDatabaseInaccessible, errorUserCanceled, errorAnotherWorkoutSessionStarted }; public var code: Code { fatalError() } }
public enum HKAuthorizationStatus: Int, Sendable { case notDetermined, sharingDenied, sharingAuthorized }
public enum HKAuthorizationRequestStatus: Int, Sendable { case unknown, shouldRequest, unnecessary }

public struct HKQuantityTypeIdentifier: RawRepresentable, Hashable, Sendable {
    public var rawValue: String; public init(rawValue: String) { fatalError() }
    public static var heartRate: Self { fatalError() }
    public static var restingHeartRate: Self { fatalError() }
    public static var activeEnergyBurned: Self { fatalError() }
    public static var basalEnergyBurned: Self { fatalError() }
    public static var bodyMass: Self { fatalError() }
    public static var bodyFatPercentage: Self { fatalError() }
    public static var height: Self { fatalError() }
    public static var stepCount: Self { fatalError() }
    public static var distanceWalkingRunning: Self { fatalError() }
    public static var distanceCycling: Self { fatalError() }
    public static var distanceSwimming: Self { fatalError() }
    public static var distanceWheelchair: Self { fatalError() }
    public static var distanceDownhillSnowSports: Self { fatalError() }
    public static var appleExerciseTime: Self { fatalError() }
}
public struct HKCharacteristicTypeIdentifier: RawRepresentable, Hashable, Sendable { public var rawValue: String; public init(rawValue: String) { fatalError() } }
open class HKObjectType: NSObject, @unchecked Sendable {
    open var identifier: String { fatalError() }
    open class func quantityType(forIdentifier identifier: HKQuantityTypeIdentifier) -> HKQuantityType? { fatalError() }
    open class func workoutType() -> HKWorkoutType { fatalError() }
    open class func activitySummaryType() -> HKObjectType { fatalError() }
}
open class HKSampleType: HKObjectType, @unchecked Sendable {}
open class HKQuantityType: HKSampleType, @unchecked Sendable {
    public init(_ identifier: HKQuantityTypeIdentifier) { fatalError() }
}
open class HKWorkoutType: HKSampleType, @unchecked Sendable {}

open class HKUnit: NSObject, @unchecked Sendable {
    public convenience init(from string: String) { fatalError() }
    open class func gram() -> HKUnit { fatalError() }
    open class func gramUnit(with prefix: HKMetricPrefix) -> HKUnit { fatalError() }
    open class func pound() -> HKUnit { fatalError() }
    open class func meter() -> HKUnit { fatalError() }
    open class func meterUnit(with prefix: HKMetricPrefix) -> HKUnit { fatalError() }
    open class func inch() -> HKUnit { fatalError() }
    open class func mile() -> HKUnit { fatalError() }
    open class func second() -> HKUnit { fatalError() }
    open class func minute() -> HKUnit { fatalError() }
    open class func hour() -> HKUnit { fatalError() }
    open class func count() -> HKUnit { fatalError() }
    open class func percent() -> HKUnit { fatalError() }
    open class func kilocalorie() -> HKUnit { fatalError() }
    open class func joule() -> HKUnit { fatalError() }
    open func unitDivided(by unit: HKUnit) -> HKUnit { fatalError() }
    open func unitMultiplied(by unit: HKUnit) -> HKUnit { fatalError() }
}
public enum HKMetricPrefix: Int, Sendable { case none, pico, nano, micro, milli, centi, deci, deca, hecto, kilo, mega, giga, tera }
open class HKQuantity: NSObject, @unchecked Sendable {
    public init(unit: HKUnit, doubleValue value: Double) { fatalError() }
    open func doubleValue(for unit: HKUnit) -> Double { fatalError() }
}
open class HKDevice: NSObject, @unchecked Sendable { open class func local() -> HKDevice { fatalError() } }
open class HKSource: NSObject, @unchecked Sendable { open var name: String { fatalError() }; open var bundleIdentifier: String { fatalError() } }
open class HKSourceRevision: NSObject, @unchecked Sendable { open var source: HKSource { fatalError() } }
open class HKObject: NSObject, @unchecked Sendable { open var uuid: UUID { fatalError() }; open var metadata: [String: Any]? { fatalError() }; open var device: HKDevice? { fatalError() }; open var sourceRevision: HKSourceRevision { fatalError() } }
open class HKSample: HKObject, @unchecked Sendable { open var startDate: Date { fatalError() }; open var endDate: Date { fatalError() }; open var sampleType: HKSampleType { fatalError() } }
open class HKQuantitySample: HKSample, @unchecked Sendable {
    public init(type quantityType: HKQuantityType, quantity: HKQuantity, start startDate: Date, end endDate: Date) { fatalError() }
    public init(type quantityType: HKQuantityType, quantity: HKQuantity, start startDate: Date, end endDate: Date, metadata: [String: Any]?) { fatalError() }
    open var quantity: HKQuantity { fatalError() }
    open var quantityType: HKQuantityType { fatalError() }
}
open class HKWorkoutEvent: NSObject, @unchecked Sendable {}
open class HKWorkout: HKSample, @unchecked Sendable {
    open var workoutActivityType: HKWorkoutActivityType { fatalError() }
    open var duration: TimeInterval { fatalError() }
    open var totalDistance: HKQuantity? { fatalError() }
    open var totalEnergyBurned: HKQuantity? { fatalError() }
    open func statistics(for quantityType: HKQuantityType) -> HKStatistics? { fatalError() }
}
public enum HKWorkoutActivityType: UInt, Sendable { case functionalStrengthTraining = 20, traditionalStrengthTraining = 50, crossTraining = 11, running = 37, walking = 52, cycling = 13, coreTraining = 59, highIntensityIntervalTraining = 63, flexibility = 62, elliptical = 16, rowing = 35, stairClimbing = 44, jumpRope = 64, mixedCardio = 73, other = 3000 }
public enum HKWorkoutSessionLocationType: Int, Sendable { case unknown = 1, indoor, outdoor }
open class HKWorkoutConfiguration: NSObject, @unchecked Sendable {
    public override init() { fatalError() }
    open var activityType: HKWorkoutActivityType { get { fatalError() } set {} }
    open var locationType: HKWorkoutSessionLocationType { get { fatalError() } set {} }
}
public struct HKStatisticsOptions: OptionSet, Sendable { public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }; public static var cumulativeSum: Self { fatalError() }; public static var discreteAverage: Self { fatalError() }; public static var discreteMin: Self { fatalError() }; public static var discreteMax: Self { fatalError() }; public static var mostRecent: Self { fatalError() } }
open class HKStatistics: NSObject, @unchecked Sendable {
    open var quantityType: HKQuantityType { fatalError() }
    open var startDate: Date { fatalError() }
    open var endDate: Date { fatalError() }
    open func sumQuantity() -> HKQuantity? { fatalError() }
    open func averageQuantity() -> HKQuantity? { fatalError() }
    open func minimumQuantity() -> HKQuantity? { fatalError() }
    open func maximumQuantity() -> HKQuantity? { fatalError() }
    open func mostRecentQuantity() -> HKQuantity? { fatalError() }
    open func mostRecentQuantityDateInterval() -> DateInterval? { fatalError() }
}

public struct HKQueryOptions: OptionSet, Sendable { public var rawValue: UInt; public init(rawValue: UInt) { fatalError() }; public static var strictStartDate: Self { fatalError() }; public static var strictEndDate: Self { fatalError() } }
public let HKObjectQueryNoLimit: Int = 0
public let HKSampleSortIdentifierStartDate: String = ""
public let HKSampleSortIdentifierEndDate: String = ""
open class HKQuery: NSObject, @unchecked Sendable {
    open class func predicateForSamples(withStart startDate: Date?, end endDate: Date?, options: HKQueryOptions = []) -> NSPredicate { fatalError() }
    open class func predicateForObjects(withMetadataKey key: String, allowedValues: [Any]) -> NSPredicate { fatalError() }
    open class func predicateForObject(with UUID: UUID) -> NSPredicate { fatalError() }
}
open class HKSampleQuery: HKQuery, @unchecked Sendable {
    public init(sampleType: HKSampleType, predicate: NSPredicate?, limit: Int, sortDescriptors: [NSSortDescriptor]?, resultsHandler: @escaping @Sendable (HKSampleQuery, [HKSample]?, (any Error)?) -> Void) { fatalError() }
}
open class HKAnchoredObjectQuery: HKQuery, @unchecked Sendable {}

open class HKHealthStore: NSObject, @unchecked Sendable {
    open class func isHealthDataAvailable() -> Bool { fatalError() }
    open func authorizationStatus(for type: HKObjectType) -> HKAuthorizationStatus { fatalError() }
    open func requestAuthorization(toShare typesToShare: Set<HKSampleType>, read typesToRead: Set<HKObjectType>) async throws { fatalError() }
    open func requestAuthorization(toShare typesToShare: Set<HKSampleType>?, read typesToRead: Set<HKObjectType>?, completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func statusForAuthorizationRequest(toShare typesToShare: Set<HKSampleType>, read typesToRead: Set<HKObjectType>) async throws -> HKAuthorizationRequestStatus { fatalError() }
    open func save(_ object: HKObject) async throws { fatalError() }
    open func save(_ object: HKObject, withCompletion completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func save(_ objects: [HKObject]) async throws { fatalError() }
    open func delete(_ object: HKObject) async throws { fatalError() }
    @discardableResult open func deleteObjects(of objectType: HKObjectType, predicate: NSPredicate) async throws -> Int { fatalError() }
    open func execute(_ query: HKQuery) { fatalError() }
    open func stop(_ query: HKQuery) { fatalError() }
    #if !WATCH_STUB
    open var workoutSessionMirroringStartHandler: (@Sendable (HKWorkoutSession) -> Void)? { get { fatalError() } set {} }
    open func startWatchApp(toHandle workoutConfiguration: HKWorkoutConfiguration) async throws { fatalError() }
    open func startWatchApp(with workoutConfiguration: HKWorkoutConfiguration, completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    #else
    open func recoverActiveWorkoutSession() async throws -> HKWorkoutSession? { fatalError() }
    open func recoverActiveWorkoutSession(completion: @escaping @Sendable (HKWorkoutSession?, (any Error)?) -> Void) { fatalError() }
    #endif
}

open class HKWorkoutBuilder: NSObject, @unchecked Sendable {
    public init(healthStore: HKHealthStore, configuration: HKWorkoutConfiguration, device: HKDevice?) { fatalError() }
    open var startDate: Date? { fatalError() }
    open var endDate: Date? { fatalError() }
    open var elapsedTime: TimeInterval { fatalError() }
    open func elapsedTime(at date: Date) -> TimeInterval { fatalError() }
    open func beginCollection(at startDate: Date) async throws { fatalError() }
    open func beginCollection(withStart startDate: Date, completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func endCollection(at endDate: Date) async throws { fatalError() }
    open func endCollection(withEnd endDate: Date, completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func addMetadata(_ metadata: [String: Any]) async throws { fatalError() }
    open func addMetadata(_ metadata: [String: Any], completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func addSamples(_ samples: [HKSample]) async throws { fatalError() }
    open func add(_ samples: [HKSample], completion: @escaping @Sendable (Bool, (any Error)?) -> Void) { fatalError() }
    open func finishWorkout() async throws -> HKWorkout? { fatalError() }
    open func finishWorkout(completion: @escaping @Sendable (HKWorkout?, (any Error)?) -> Void) { fatalError() }
    open func discardWorkout() { fatalError() }
    open func statistics(for quantityType: HKQuantityType) -> HKStatistics? { fatalError() }
}

public enum HKWorkoutSessionState: Int, Sendable { case notStarted = 1, running, ended, paused, prepared, stopped }
public protocol HKWorkoutSessionDelegate: NSObjectProtocol {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date)
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error)
    func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data])
}
extension HKWorkoutSessionDelegate { public func workoutSession(_ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]) {} }
open class HKWorkoutSession: NSObject, @unchecked Sendable {
    open weak var delegate: (any HKWorkoutSessionDelegate)?
    open var state: HKWorkoutSessionState { fatalError() }
    open var startDate: Date? { fatalError() }
    open var endDate: Date? { fatalError() }
    open var workoutConfiguration: HKWorkoutConfiguration { fatalError() }
    open func pause() { fatalError() }
    open func resume() { fatalError() }
    open func stopActivity(with date: Date?) { fatalError() }
    open func end() { fatalError() }
    open func sendToRemoteWorkoutSession(data: Data) async throws { fatalError() }
    #if WATCH_STUB
    public init(healthStore: HKHealthStore, configuration workoutConfiguration: HKWorkoutConfiguration) throws { fatalError() }
    open func prepare() { fatalError() }
    open func startActivity(with date: Date?) { fatalError() }
    open func associatedWorkoutBuilder() -> HKLiveWorkoutBuilder { fatalError() }
    open func startMirroringToCompanionDevice() async throws { fatalError() }
    #endif
}
#if WATCH_STUB
public protocol HKLiveWorkoutBuilderDelegate: NSObjectProtocol {
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>)
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder)
}
open class HKLiveWorkoutDataSource: NSObject, @unchecked Sendable {
    public init(healthStore: HKHealthStore, workoutConfiguration configuration: HKWorkoutConfiguration?) { fatalError() }
    open var typesToCollect: Set<HKQuantityType> { fatalError() }
    open func enableCollection(for quantityType: HKQuantityType, predicate: NSPredicate?) { fatalError() }
    open func disableCollection(for quantityType: HKQuantityType) { fatalError() }
}
open class HKLiveWorkoutBuilder: HKWorkoutBuilder, @unchecked Sendable {
    open weak var delegate: (any HKLiveWorkoutBuilderDelegate)?
    open var dataSource: HKLiveWorkoutDataSource? { get { fatalError() } set {} }
    open var shouldCollectWorkoutEvents: Bool { get { fatalError() } set {} }
}
#endif

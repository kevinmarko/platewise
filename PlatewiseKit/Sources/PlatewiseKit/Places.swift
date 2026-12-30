import Foundation

/// Barbell plates of one size. A pair is one plate for each end of the bar.
public struct PlatePairs: Codable, Hashable, Sendable {
    public var kg: Double
    public var pairs: Int
    public init(kg: Double, pairs: Int) { self.kg = kg; self.pairs = pairs }
}

/// Somewhere you train: its equipment and, if you list them, the exact weights there.
public struct Place: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var equipment: [Equipment]
    public var barKg: Double
    public var smallestPlateKg: Double
    /// Each dumbbell weight there is. nil: not listed. Empty counts as not listed for suggestions.
    public var dumbbellsKg: [Double]?
    /// The plates there are. nil: any number of every size down to the smallest.
    public var plates: [PlatePairs]?
    public init(id: String = uid(), name: String, equipment: [Equipment], barKg: Double, smallestPlateKg: Double, dumbbellsKg: [Double]? = nil, plates: [PlatePairs]? = nil) {
        self.id = id; self.name = name; self.equipment = equipment; self.barKg = barKg; self.smallestPlateKg = smallestPlateKg; self.dumbbellsKg = dumbbellsKg; self.plates = plates
    }
}

/// `Profile.equipment`, `barKg` and `smallestPlateKg` are always those of the current place, so everything that reads them
/// (and backups, the Watch and the web app) needs to know nothing about places. Those three fields win over the stored copy
/// of the current place, which is only brought up to date when another place is chosen.
public extension Profile {
    static let maxPlaces = 5
    private static var firstPlaceId: String { "main" }

    /// Every place. Settings saved before places existed make exactly one.
    var allPlaces: [Place] {
        guard let stored = places, !stored.isEmpty else {
            let gym = equipment.contains(.machine) || equipment.contains(.cable)
            return [Place(id: Self.firstPlaceId, name: gym ? "Gym" : "Home", equipment: equipment, barKg: barKg, smallestPlateKg: smallestPlateKg)]
        }
        let chosen = stored.contains { $0.id == placeId } ? placeId : stored[0].id
        return stored.map { p in
            guard p.id == chosen else { return p }
            var p = p; p.equipment = equipment; p.barKg = barKg; p.smallestPlateKg = smallestPlateKg
            return p
        }
    }
    var currentPlace: Place {
        let list = allPlaces
        return list.first { $0.id == placeId } ?? list[0]
    }
    /// The dumbbells listed for the current place, or nil.
    var ownedDumbbellsKg: [Double]? {
        guard places != nil, let list = currentPlace.dumbbellsKg?.filter({ $0 > 0 }), !list.isEmpty else { return nil }
        return list
    }
    /// The plates listed for the current place, or nil.
    var ownedPlates: [PlatePairs]? {
        guard places != nil, let list = currentPlace.plates?.filter({ $0.kg > 0 && $0.pairs > 0 }), !list.isEmpty else { return nil }
        return list
    }

    /// Changes the display unit. A bar or smallest plate left at the old unit's usual one becomes the new unit's usual one.
    /// Weights you set yourself, and the plates and dumbbells you listed, are things in the room: they stay as they are.
    mutating func setUnit(_ new: WeightUnit) {
        guard new != unit else { return }
        let old = unit, listed = ownedPlates != nil
        func usualPlate(_ u: WeightUnit) -> Double { toKg(u == .lb ? 2.5 : 1.25, u) }
        func bar(_ kg: Double) -> Double { abs(kg - toKg(defaultBar(old), old)) < 0.01 ? toKg(defaultBar(new), new) : kg }
        func plate(_ kg: Double) -> Double { abs(kg - usualPlate(old)) < 0.01 ? usualPlate(new) : kg }
        unit = new
        barKg = bar(barKg)
        if !listed { smallestPlateKg = plate(smallestPlateKg) }
        places = places?.map { place in
            var p = place
            p.barKg = bar(p.barKg)
            if (p.plates ?? []).isEmpty { p.smallestPlateKg = plate(p.smallestPlateKg) }
            return p
        }
    }

    /// Stores the list and copies the chosen place into the fields the rest of the app reads.
    private mutating func keep(_ list: [Place], current: String) {
        let chosen = list.first { $0.id == current } ?? list[0]
        places = list; placeId = chosen.id
        equipment = chosen.equipment; barKg = chosen.barKg; smallestPlateKg = chosen.smallestPlateKg
    }
    mutating func selectPlace(_ id: String) {
        let list = allPlaces
        guard list.contains(where: { $0.id == id }) else { return }
        keep(list, current: id)
    }
    /// A new, empty place with your usual bar. The current place stays. nil when there are already five.
    @discardableResult mutating func addPlace(name: String? = nil) -> Place? {
        var list = allPlaces
        guard list.count < Self.maxPlaces else { return nil }
        let current = currentPlace.id, taken = Set(list.map(\.name))
        let typed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let free = (["Home", "Gym"] + (2...Self.maxPlaces + 1).map { "Place \($0)" }).first { !taken.contains($0) } ?? "Place"
        let new = Place(name: typed.isEmpty ? free : typed, equipment: [.bodyweight], barKg: barKg, smallestPlateKg: smallestPlateKg)
        list.append(new)
        keep(list, current: current)
        return new
    }
    mutating func changePlace(_ id: String, _ change: (inout Place) -> Void) {
        var list = allPlaces
        guard let i = list.firstIndex(where: { $0.id == id }) else { return }
        let current = currentPlace.id
        var p = list[i]
        change(&p)
        p.id = id
        if p.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { p.name = list[i].name }
        p.dumbbellsKg = p.dumbbellsKg.map { $0.filter { $0 > 0 }.sorted() }
        // With plates listed, the smallest one is a fact rather than a setting.
        if let least = p.plates?.filter({ $0.pairs > 0 }).map(\.kg).min() { p.smallestPlateKg = least }
        list[i] = p
        keep(list, current: current)
    }
    /// False for the only place. Deleting the current one moves you to the first that is left.
    @discardableResult mutating func removePlace(_ id: String) -> Bool {
        var list = allPlaces
        guard list.count > 1, let i = list.firstIndex(where: { $0.id == id }) else { return false }
        let current = currentPlace.id
        list.remove(at: i)
        keep(list, current: current)
        return true
    }
}

public extension AppModel {
    var places: [Place] { profile?.allPlaces ?? [] }
    var currentPlace: Place? { profile?.currentPlace }
    func selectPlace(_ id: String) { updateProfile { $0.selectPlace(id) } }
    @discardableResult func addPlace(name: String? = nil) -> Place? {
        var new: Place?
        updateProfile { new = $0.addPlace(name: name) }
        return new
    }
    func changePlace(_ id: String, _ change: (inout Place) -> Void) { updateProfile { $0.changePlace(id, change) } }
    func deletePlace(_ id: String) { updateProfile { $0.removePlace(id) } }
}

// MARK: Loading a bar from the plates there are

/// Every way to load one end of the bar, keyed by total: the fewest plates that make it, heaviest first.
/// `total` is exact, in display units; `plates` are the numbers stamped on them.
func sideLoads(_ owned: [PlatePairs], _ unit: WeightUnit) -> [(total: Double, plates: [Double])] {
    var out: [(total: Double, plates: [Double])] = [(0, [])]
    // Sums within 0.05 of each other are the same load.
    var index: [Int: Int] = [0: 0]
    for p in owned.sorted(by: { $0.kg > $1.kg }) where p.kg > 0 {
        let exact = unit == .kg ? p.kg : p.kg / kgPerLb, stamped = fromKg(p.kg, unit)
        for _ in 0..<min(max(p.pairs, 0), 10) {
            // Each pair is added to the loads as they were before it. An entry replaced below already holds this pair, and adding it again would use a pair that is not there.
            let before = out
            for i in before.indices {
                let total = before[i].total + exact, key = Int((total * 20).rounded())
                if let j = index[key] {
                    if out[j].plates.count > before[i].plates.count + 1 { out[j] = (total, (before[i].plates + [stamped]).sorted(by: >)) }
                } else {
                    index[key] = out.count
                    out.append((total, (before[i].plates + [stamped]).sorted(by: >)))
                }
            }
        }
    }
    return out.sorted { $0.total < $1.total }
}

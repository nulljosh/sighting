import Foundation

/// How far apart things are, and which found pet could be which lost one. No screens in here, so it is tested on its own.
struct Spot: Equatable {
    let lat, lng: Double
    /// Kilometres, over the surface of the Earth.
    func km(to b: Spot) -> Double {
        let r = Double.pi / 180, dLat = (b.lat - lat) * r, dLng = (b.lng - lng) * r
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat * r) * cos(b.lat * r) * sin(dLng / 2) * sin(dLng / 2)
        return 12742 * asin(min(1, sqrt(h)))
    }
}

enum Near {
    /// The words that say what a pet is: "Orange tabby cat" and "cat, orange" share two.
    static func words(_ s: String?) -> Set<String> {
        let skip: Set = ["and", "the", "with", "domestic", "mix", "mixed", "breed", "unknown", "very"]
        return Set((s ?? "").lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 2 && !skip.contains($0) }.map { $0.hasSuffix("s") && $0.count > 3 ? String($0.dropLast()) : $0 })
    }

    /// How well a found pet fits a lost one, or nil when it can't be the same animal. It has to be the same kind of animal, within 40 km,
    /// and found no more than two days before the other was last seen (people get dates a little wrong).
    static func fit(lost: Listing, found: Listing, km: Double?) -> Int? {
        guard lost.type == .lost, found.type == .found, lost.status == .active, found.status == .active else { return nil }
        guard let km, km <= 40, found.lastSeen > lost.lastSeen.addingTimeInterval(-2 * 86_400) else { return nil }
        if let a = sex(lost.sex), let b = sex(found.sex), a != b { return nil }
        if let a = lost.tag_number?.filter(\.isNumber), a.count >= 6, a == found.tag_number?.filter(\.isNumber) { return 100 }   // the chip settles it
        let kind = words(lost.species).intersection(words(found.species)).count
        guard kind > 0 else { return nil }
        return kind * 3 + words(lost.color).intersection(words(found.color)).count * 3 + (km <= 5 ? 3 : km <= 15 ? 1 : 0)
    }
    static func sex(_ s: String?) -> Character? { s?.trimmingCharacters(in: .whitespaces).lowercased().first.flatMap { "mf".contains($0) ? $0 : nil } }

    /// The other side of the board that could be this pet, best first, five at most.
    static func matches(for l: Listing, in all: [Listing], at spot: (Listing) -> Spot?) -> [Listing] {
        guard let here = spot(l) else { return [] }
        return all.compactMap { o -> (Listing, Int, Double)? in
            guard o.id != l.id, let km = spot(o).map(here.km) else { return nil }
            return (l.type == .lost ? fit(lost: l, found: o, km: km) : fit(lost: o, found: l, km: km)).map { (o, $0, km) }
        }.sorted { ($1.1, $0.2) < ($0.1, $1.2) }.prefix(5).map(\.0)
    }
}

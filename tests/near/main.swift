import Foundation

// swiftc ios/Sighting/Listing.swift ios/Sighting/Near.swift tests/near/main.swift -o /tmp/near && /tmp/near
func pet(_ type: String, _ species: String, color: String = "", sex: String = "", tag: String = "", seen: String = "2026-12-20", status: String = "active", lat: Double = 49.10, lng: Double = -122.66) -> Listing {
    let row: [String: Any] = ["id": UUID().uuidString, "created_at": 0, "type": type, "species": species, "color": color, "sex": sex, "tag_number": tag, "last_seen_location": "Langley BC", "last_seen_at": seen, "status": status, "lat": lat, "lng": lng]
    return try! JSONDecoder().decode(Listing.self, from: JSONSerialization.data(withJSONObject: row))
}
func spot(_ l: Listing) -> Spot? { l.lat.flatMap { a in l.lng.map { Spot(lat: a, lng: $0) } } }
func check(_ ok: Bool, _ what: String) { print(ok ? "ok  " : "FAIL", what); if !ok { exit(1) } }

let vancouver = Spot(lat: 49.2827, lng: -123.1207), toronto = Spot(lat: 43.6532, lng: -79.3832)
check(abs(vancouver.km(to: toronto) - 3360) < 20, "Vancouver to Toronto is about 3,360 km")
check(vancouver.km(to: vancouver) == 0, "no distance to itself")

let lost = pet("lost", "Tabby cat", color: "Orange and white", sex: "male")
let same = pet("found", "Cat", color: "white, orange", sex: "M", seen: "2026-12-22")
let plain = pet("found", "cat", color: "black", seen: "2026-12-22")
let far = pet("found", "cat", color: "orange", lat: 43.65, lng: -79.38)
let dog = pet("found", "Dog", color: "orange"), female = pet("found", "cat", color: "orange", sex: "female")
let before = pet("found", "cat", color: "orange", seen: "2026-12-10"), home = pet("found", "cat", color: "orange", status: "resolved")
let board = [plain, far, dog, female, before, home, same, lost]
check(Near.matches(for: lost, in: board, at: spot).map(\.id) == [same.id, plain.id], "the same coat first, and never a dog, a female, a far one, an earlier one or one already home")
check(Near.matches(for: same, in: board, at: spot).map(\.id) == [lost.id], "it works from the found side too")
check(Near.matches(for: lost, in: board, at: { _ in nil }).isEmpty, "nothing without a place")
let chip = pet("found", "Unknown animal", tag: "985 112 004 567 890", seen: "2026-12-21")
check(Near.matches(for: pet("lost", "cat", tag: "985112004567890"), in: [plain, chip], at: spot).first?.id == chip.id, "a chip number settles it")

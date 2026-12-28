import CoreLocation
import Foundation
import Observation

@MainActor @Observable
final class ListingStore {
    private var account: Account { .shared }

    var listings: [Listing] = []
    var loading = false
    var errorMessage: String?

    /// listing id -> edit_token, for listings posted from this device (Craigslist-style edit links).
    private(set) var myTokens: [String: String] = UserDefaults.standard.dictionary(forKey: "editTokens") as? [String: String] ?? [:]

    func token(for listing: Listing) -> UUID? {
        myTokens[listing.id.uuidString].flatMap(UUID.init(uuidString:))
    }

    private func remember(id: UUID, token: UUID) {
        myTokens[id.uuidString] = token.uuidString
        UserDefaults.standard.set(myTokens, forKey: "editTokens")
    }

    /// Posts and posters hidden on this device (App Review 1.2: hide and block for public posts).
    private(set) var hidden: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "hiddenListings") ?? [])

    func isHidden(_ l: Listing) -> Bool {
        hidden.contains(l.id.uuidString) || l.user_id.map { hidden.contains("user:" + $0) } == true
    }

    /// Hides one post, or every post by its poster when they were signed in.
    func hide(_ l: Listing, poster: Bool) {
        hidden.insert(poster ? "user:" + (l.user_id ?? "") : l.id.uuidString)
        UserDefaults.standard.set(Array(hidden), forKey: "hiddenListings")
    }

    func load() async {
        loading = true
        defer { loading = false }
        do {
            let data = try await account.call("GET", "/rest/listings?select=*&order=created_at.desc&limit=500")
            listings = try Self.readable(data)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Anyone can post, so one row the app can't read is skipped. It must never take the whole board down.
    nonisolated static func readable(_ data: Data) throws -> [Listing] {
        struct Maybe: Decodable {
            let listing: Listing?
            init(from d: Decoder) { listing = try? Listing(from: d) }
        }
        return try JSONDecoder.api.decode([Maybe].self, from: data).compactMap(\.listing)
    }

    func post(_ new: NewListing) async -> Bool {
        do {
            // Signed in, the post is tied to the account; otherwise the edit token is the only key.
            let data = try await account.call("POST", "/rpc/create_listing", raw: (try JSONEncoder().encode(new), "application/json"), authed: account.isSignedIn)
            let created = try JSONDecoder.api.decode(Listing.self, from: data)
            if let token = created.edit_token { remember(id: created.id, token: token) }
            listings.insert(created, at: 0)
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Your own post resolves with its edit token; anyone signed in can mark a pet reunited
    /// too (the poster gets an email), same as the web board.
    func resolve(_ listing: Listing) async {
        let id = listing.id.uuidString.lowercased()
        do {
            if let token = token(for: listing) {
                _ = try await account.call("POST", "/rpc/update_listing", json: ["p_id": id, "p_token": token.uuidString.lowercased(), "p_status": "resolved"])
            } else if account.isSignedIn {
                _ = try await account.call("POST", "/rpc/resolve_listing", json: ["p_id": id], authed: true)
                _ = try? await account.call("POST", "/functions/notify-found", json: ["listingId": id])
            } else { return }
            if let i = listings.firstIndex(where: { $0.id == listing.id }) {
                listings[i].status = .resolved
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func uploadPhoto(_ data: Data) async -> String? {
        struct Uploaded: Decodable { let url: String }
        do {
            let res = try await account.call("POST", "/storage/pet-photos/\(UUID().uuidString).jpg", raw: (data, "image/jpeg"))
            return try JSONDecoder().decode(Uploaded.self, from: res).url
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// The species people actually post, for the filter.
    var kinds: [String] { Array(Set(listings.map(\.kind).filter { !$0.isEmpty })).sorted() }

    /// Board tab, species, a free-text query over the searchable fields, then the sort.
    func visible(board: Board, kind: String?, query: String, order: Order) -> [Listing] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let shown = listings.filter { l in
            if isHidden(l) { return false }
            if (board == .reunited) != (l.status == .resolved) { return false }
            if board == .lost && l.type != .lost || board == .found && l.type != .found { return false }
            if let kind, l.kind != kind { return false }
            guard !q.isEmpty else { return true }
            return [l.pet_name, l.species, l.color, l.description, l.tag_number, l.last_seen_location]
                .compactMap { $0?.lowercased() }
                .contains { $0.contains(q) }
        }
        switch order {
        case .newest: return shown
        case .lastSeen: return shown.sorted { $0.lastSeen > $1.lastSeen }
        case .nearest:
            // Posts with no known place go last, newest first as they came.
            return shown.enumerated().map { ($0.offset, $0.element, km(to: $0.element) ?? .infinity) }.sorted { ($0.2, $0.0) < ($1.2, $1.0) }.map(\.1)
        }
    }

    // MARK: Places

    /// Where you are, once you ask for the nearest pets. Never saved, and never sent to our server.
    private(set) var here: CLLocationCoordinate2D?
    private(set) var finding = false
    private let finder = Finder()

    /// Asks for the location the first time. False when it was refused or could not be found.
    func findMe() async -> Bool {
        if here != nil { return true }
        finding = true; defer { finding = false }
        here = await finder.once()?.coordinate
        return here != nil
    }

    func km(to l: Listing) -> Double? {
        guard let here, let at = spot(for: l) else { return nil }
        return Spot(lat: here.latitude, lng: here.longitude).km(to: Spot(lat: at.latitude, lng: at.longitude))
    }

    /// The posts on the other side of the board that could be this pet.
    func matches(for l: Listing) -> [Listing] {
        Near.matches(for: l, in: listings.filter { !isHidden($0) }) { spot(for: $0).map { Spot(lat: $0.latitude, lng: $0.longitude) } }
    }

    /// Places looked up from their text, for posts that never saved coordinates.
    private(set) var spots: [String: CLLocationCoordinate2D] = [:]

    func spot(for l: Listing) -> CLLocationCoordinate2D? {
        if let lat = l.lat, let lng = l.lng { return .init(latitude: lat, longitude: lng) }
        return spots[l.last_seen_location]
    }

    /// Apple's geocoder, one place at a time (it throttles bursts). Text with fewer than two
    /// words ("unknown") is skipped, the same rule as the web.
    func locate(_ list: [Listing]) async {
        for place in Set(list.filter { $0.lat == nil }.map(\.last_seen_location)) where spots[place] == nil {
            if let hit = await Self.geocode(place) { spots[place] = hit }
        }
    }

    static func geocode(_ text: String) async -> CLLocationCoordinate2D? {
        let clean = text.replacingOccurrences(of: #"\(.*?\)"#, with: "", options: .regularExpression)
        guard clean.split(separator: " ").count >= 2 else { return nil }
        return try? await CLGeocoder().geocodeAddressString(clean).first?.location?.coordinate
    }
}

enum Order: String, CaseIterable, Identifiable {
    case newest = "Newest posts", lastSeen = "Last seen", nearest = "Nearest to me"
    var id: String { rawValue }
}

/// One answer from the location service, asking for permission first when it has to.
@MainActor final class Finder: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: [CheckedContinuation<CLLocation?, Never>] = []

    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyHundredMeters }

    func once() async -> CLLocation? {
        await withCheckedContinuation { c in
            waiting.append(c)
            guard waiting.count == 1 else { return }
            switch manager.authorizationStatus {
            case .notDetermined: manager.requestWhenInUseAuthorization()
            case .denied, .restricted: finish(nil)
            default: manager.requestLocation()
            }
        }
    }
    private func finish(_ l: CLLocation?) { let all = waiting; waiting = []; all.forEach { $0.resume(returning: l) } }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        guard !waiting.isEmpty else { return }
        switch m.authorizationStatus { case .notDetermined: break; case .denied, .restricted: finish(nil); default: m.requestLocation() }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { finish(l.last) }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { finish(nil) }
}

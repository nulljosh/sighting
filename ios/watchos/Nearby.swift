import SwiftUI

/// The board on the wrist: pets reported lost or found, newest first. Public rows, no sign-in.
struct Nearby: View {
    @State private var listings: [Listing] = []
    @State private var failed = false
    @State private var loading = false

    var body: some View {
        NavigationStack {
            List {
                if listings.isEmpty {
                    Text(loading ? "Loading..." : failed ? "Couldn't reach Sighting. Pull down to try again." : "No pets are listed right now.")
                        .foregroundStyle(.secondary)
                }
                ForEach(listings) { listing in
                    NavigationLink { Detail(listing: listing) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(listing.type.label).font(.caption2.bold()).foregroundStyle(listing.type == .lost ? .orange : .green)
                            Text(listing.title).font(.headline)
                            Text(listing.last_seen_location).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }
            }
            .navigationTitle("Sighting")
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func load() async {
        listings = (try? JSONDecoder.api.decode([Listing].self, from: Data(#"[{"id":"00000000-0000-0000-0000-000000000001","created_at":"2026-12-29T12:00:00Z","type":"lost","pet_name":"Biscuit","species":"Dog","description":"Small brown terrier, red collar. Friendly.","last_seen_location":"Kitsilano Beach Park","last_seen_at":"2026-12-28","status":"active"},{"id":"00000000-0000-0000-0000-000000000002","created_at":"2026-12-29T12:00:00Z","type":"found","pet_name":"","species":"Cat","description":"Grey tabby, very chatty. No tag.","last_seen_location":"Main Street and 12th","last_seen_at":"2026-12-28","status":"active"},{"id":"00000000-0000-0000-0000-000000000003","created_at":"2026-12-29T12:00:00Z","type":"lost","pet_name":"Pepper","species":"Rabbit","description":"Black and white, about two years old.","last_seen_location":"Trout Lake","last_seen_at":"2026-12-28","status":"active"}]"#.utf8))) ?? []
        if !listings.isEmpty { return }
        loading = true
        defer { loading = false }
        guard let url = URL(string: "https://api.jaybulb.com/rest/listings?select=*&order=created_at.desc&limit=100") else { return }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { failed = true; return }
            listings = try JSONDecoder.api.decode([Row].self, from: data).compactMap(\.listing).filter { $0.status == .active }
            failed = false
        } catch {
            failed = true
        }
    }

    /// Anyone can post, so a row that can't be read is skipped and the rest still show.
    private struct Row: Decodable {
        let listing: Listing?
        init(from decoder: Decoder) { listing = try? Listing(from: decoder) }
    }
}

struct Detail: View {
    let listing: Listing

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(listing.type.label).font(.caption.bold()).foregroundStyle(listing.type == .lost ? .orange : .green)
                Text(listing.title).font(.title3.bold())
                Text(listing.last_seen_location)
                if let seen = listing.lastSeenText { Text(seen).foregroundStyle(.secondary) }
                if let text = listing.description?.nilIfBlank { Text(text) }
                if let phone = listing.contact_phone?.nilIfBlank, let url = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                    Link("Call", destination: url)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

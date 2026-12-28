import MapKit
import SwiftUI

struct ListingDetailView: View {
    @Environment(ListingStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var account = Account.shared
    let listing: Listing
    var open: (Listing) -> Void = { _ in }
    @State private var poster: URL?
    @State private var confirming = false

    private var current: Listing {
        store.listings.first { $0.id == listing.id } ?? listing
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let url = current.photo_url.flatMap(URL.init(string:)) {
                    AsyncImage(url: url) { $0.resizable().scaledToFit() } placeholder: { Color.gray.opacity(0.15) }
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .accessibilityLabel("Photo of \(current.title)")
                        #if os(macOS)
                        // A tall photo would otherwise fill the window and hide the contact details.
                        .frame(height: 360)
                        .frame(maxWidth: .infinity)
                        #endif
                }

                HStack {
                    TypeBadge(type: current.type)
                    if current.status == .resolved {
                        Label("Reunited", systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                    }
                    Spacer()
                    Text(current.created_at, format: .dateTime.month().day().hour().minute())
                        .font(.caption).foregroundStyle(.secondary)
                }

                Grid(alignment: .leading, verticalSpacing: 12) {
                    row("Species", current.species)
                    row("Color", current.color)
                    row("Tag / chip #", current.tag_number)
                    row("Sex", current.sex)
                    row("Reward", current.reward)
                    row("Last seen", current.last_seen_location)
                    row("Last seen date", current.lastSeenText)
                    row("Notes", current.description)
                }

                if let at = store.spot(for: current) {
                    Map(initialPosition: .region(.init(center: at, latitudinalMeters: 1500, longitudinalMeters: 1500))) {
                        Annotation(current.last_seen_location, coordinate: at) { Pin(listing: current) }
                    }
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                }

                contact

                matches

                if current.status == .active && (store.token(for: current) != nil || account.isSignedIn) {
                    Button("Mark reunited") { confirming = true }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .confirmationDialog("Is \(current.title) home?", isPresented: $confirming, titleVisibility: .visible) {
                            Button("Mark reunited") { Task { await store.resolve(current) } }
                        } message: { Text("The post moves to Reunited and people stop looking.") }
                }
            }
            .padding()
            .frame(maxWidth: 620, alignment: .leading)
        }
        .navigationTitle(current.title)
        .toolbar {
            ShareLink(item: current.shareURL, subject: Text("\(current.type.label): \(current.title)"))
            if let poster { ShareLink(item: poster, preview: SharePreview("Poster")) { Label("Poster", systemImage: "printer") } }
            Menu {
                if let url = reportURL { Link(destination: url) { Label("Report post", systemImage: "flag") } }
                Button("Hide post", systemImage: "eye.slash") { store.hide(current, poster: false); dismiss() }
                if current.user_id != nil {
                    Button("Block poster", systemImage: "hand.raised", role: .destructive) { store.hide(current, poster: true); dismiss() }
                }
            } label: { Label("More", systemImage: "ellipsis.circle") }
        }
        .task(id: current.id) {
            poster = nil
            poster = await Poster.pdf(for: current)
            await store.locate([current])
            // Only posts that could match are looked up, since the geocoder is slow.
            await store.locate(store.listings.filter { $0.status == .active && $0.type != current.type && !Near.words($0.species).isDisjoint(with: Near.words(current.species)) })
        }
    }

    /// Reports go to a person who reads them and removes posts that break the rules within a day.
    private var reportURL: URL? {
        var c = URLComponents(string: "mailto:trommatic@icloud.com")
        c?.queryItems = [.init(name: "subject", value: "Sighting report: \(current.id.uuidString.lowercased())"),
                         .init(name: "body", value: "What is wrong with this post?\n\n\(current.shareURL.absoluteString)")]
        return c?.url
    }

    /// Found pets that could be this lost one, or the other way around.
    @ViewBuilder
    private var matches: some View {
        let all = store.matches(for: current)
        if !all.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(current.type == .lost ? "Found nearby, could be this pet" : "Lost nearby, could be this pet").font(.headline)
                ForEach(all) { l in
                    Button { open(l) } label: { ListingRow(listing: l).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var contact: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let phone = current.contact_phone, !phone.isEmpty,
               let url = URL(string: "tel:\(phone.filter { $0.isNumber || $0 == "+" })") {
                Link(destination: url) { Label(phone, systemImage: "phone.fill") }
            }
            if let email = current.contact_email, !email.isEmpty,
               let url = mail(to: email) {
                Link(destination: url) { Label(email, systemImage: "envelope.fill") }
            }
        }
    }

    /// Built from parts, so an address or a name a stranger typed can't add recipients or text of its own.
    private func mail(to address: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"; c.path = address
        c.queryItems = [.init(name: "subject", value: "Sighting: \(current.title)")]
        return c.url
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            GridRow {
                Text(label).font(.caption).foregroundStyle(.secondary).gridColumnAlignment(.leading)
                Text(value)
            }
        }
    }
}

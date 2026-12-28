import MapKit
import SwiftUI

struct ListingsView: View {
    @Environment(ListingStore.self) private var store

    @State private var board: Board = .all
    @State private var kind: String?
    @State private var order = Order.newest
    @State private var lostMe = false
    @State private var showMap = UserDefaults.standard.bool(forKey: "shotMap") // -shotMap YES opens on the map, for store screenshots
    @State private var query = ""
    @State private var selection: Listing?
    @State private var showingPost = false
    @State private var camera: MapCameraPosition = .automatic

    private var listings: [Listing] {
        store.visible(board: board, kind: kind, query: query, order: order)
    }

    var body: some View {
        NavigationSplitView {
            Group {
                if showMap { boardMap } else {
                    List(listings, selection: $selection) { listing in
                        NavigationLink(value: listing) { ListingRow(listing: listing) }
                    }
                }
            }
            .navigationTitle("Sighting")
            .searchable(text: $query, prompt: "Name, breed, color, tag #, area")
            .searchScopes($board) {
                ForEach(Board.allCases) { Text($0.label).tag($0) }
            }
            .task(id: showMap) { if showMap { await store.locate(listings) } }
            .task(id: order) {
                guard order == .nearest else { return }
                guard await store.findMe() else { order = .newest; lostMe = true; return }
                await store.locate(listings)
            }
            .alert("Sighting can't see where you are", isPresented: $lostMe) { Button("OK") {} } message: { Text("Allow Location for Sighting in Settings, then try again. Others only see what you post.") }
            .refreshable { await store.load() }
            .overlay {
                if store.listings.isEmpty && store.loading {
                    ProgressView("Loading the board")
                } else if store.listings.isEmpty {
                    ContentUnavailableView("No listings yet", systemImage: "pawprint", description: Text("Post a lost or found pet to start the board."))
                } else if listings.isEmpty && !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else if listings.isEmpty {
                    ContentUnavailableView("Nothing here right now", systemImage: "pawprint", description: Text("Try another tab or filter."))
                }
            }
            .toolbar {
                ToolbarItem {
                    Menu {
                        Picker("Pet", selection: $kind) {
                            Text("Any pet").tag(String?.none)
                            ForEach(store.kinds, id: \.self) { Text($0.capitalized).tag(String?.some($0)) }
                        }
                        Picker("Sort", selection: $order) { ForEach(Order.allCases) { Text($0.rawValue).tag($0) } }
                    } label: {
                        Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem {
                    Toggle(isOn: $showMap) { Label("Map", systemImage: "map") }.toggleStyle(.button)
                }
                ToolbarItem {
                    Button("Post", systemImage: "plus") { showingPost = true }
                }
                ToolbarItem { AuthBar() }
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: 360) // the Mac let it collapse to a sliver
        } detail: {
            if let selection {
                ListingDetailView(listing: selection) { self.selection = $0 }
            } else {
                ContentUnavailableView("Pick a listing", systemImage: "pawprint")
            }
        }
        .sheet(isPresented: $showingPost) { PostListingView() }
        .task { if store.listings.isEmpty { await store.load() } }
        // -shotSelect YES opens the newest post, for store screenshots.
        .onChange(of: store.listings.count) { if selection == nil && UserDefaults.standard.bool(forKey: "shotSelect") { selection = listings.first } }
        .onChange(of: store.hidden) { if let s = selection, store.isHidden(s) { selection = nil } }
        .storeAlert(store, when: !showingPost)
    }

    /// Every listing with a place, pinned; a pin opens the listing like a row does.
    private var boardMap: some View {
        Map(position: $camera) {
            ForEach(listings) { l in
                if let at = store.spot(for: l) {
                    Annotation(l.title, coordinate: at) {
                        Button { selection = l } label: { Pin(listing: l) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(l.type.label): \(l.title), \(l.last_seen_location)")
                    }
                }
            }
        }
        // Places geocode one by one; refit as each lands so the map frames every pin, not just the first.
        .onChange(of: store.spots.count) { fit() }
        .onAppear { fit() }
        .onChange(of: listings.count) { fit() }
    }

    /// Frames every located pin with some margin; .automatic only framed the first place to land.
    private func fit() {
        let pts = listings.compactMap { store.spot(for: $0) }.map(MKMapPoint.init)
        guard let first = pts.first else { return }
        let rect = pts.dropFirst().reduce(MKMapRect(origin: first, size: .init(width: 0, height: 0))) {
            $0.union(MKMapRect(origin: $1, size: .init(width: 0, height: 0)))
        }
        let pad = max(rect.width, rect.height * 0.5, 40_000) * 0.4 // map points, ~6.7 per metre here: never closer than a few km
        camera = .rect(rect.insetBy(dx: -pad, dy: -pad))
    }
}

extension View {
    /// The store's error, on whichever screen is in front: an alert behind a sheet never shows.
    func storeAlert(_ store: ListingStore, when front: Bool = true) -> some View {
        alert("Something went wrong", isPresented: Binding { front && store.errorMessage != nil } set: { if !$0 { store.errorMessage = nil } }) { Button("OK") {} } message: { Text(store.errorMessage ?? "") }
    }
}

/// Lost, found and reunited differ by shape as well as colour.
struct Pin: View {
    let listing: Listing
    var body: some View {
        Circle()
            .fill(listing.status == .resolved ? Color.primary : listing.type == .lost ? Color.red : Color.green)
            .frame(width: 26, height: 26)
            .overlay(Image(systemName: listing.status == .resolved ? "checkmark" : listing.type == .lost ? "questionmark" : "pawprint.fill").font(.caption.bold()).foregroundStyle(listing.status == .resolved ? AnyShapeStyle(.background) : AnyShapeStyle(.white)))
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// "850 m", "3.2 km", or miles where people use them.
func distance(_ km: Double) -> String { Measurement(value: km, unit: UnitLength.kilometers).formatted(.measurement(width: .abbreviated, usage: .road)) }

struct ListingRow: View {
    @Environment(ListingStore.self) private var store
    let listing: Listing

    var body: some View {
        HStack(spacing: 12) {
            Thumbnail(url: listing.photo_url)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    TypeBadge(type: listing.type)
                    Text(listing.title).font(.headline)
                    if listing.status == .resolved {
                        Text("Reunited").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Text(([store.km(to: listing).map(distance)].compactMap { $0 } + [listing.last_seen_location]).joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary)
                Text(listing.created_at, format: .relative(presentation: .named))
                    .font(.caption).foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct TypeBadge: View {
    let type: ListingType

    var body: some View {
        Text(type.label.uppercased())
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(type == .lost ? Color.red.opacity(0.15) : Color.green.opacity(0.15))
            .clipShape(Capsule())
    }
}

struct Thumbnail: View {
    let url: String?

    var body: some View {
        AsyncImage(url: url.flatMap(URL.init(string:))) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: "pawprint.fill")
                .foregroundStyle(.secondary)
        }
        .frame(width: 52, height: 52)
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }
}

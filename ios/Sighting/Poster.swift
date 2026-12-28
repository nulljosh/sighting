import SwiftUI

/// The pole poster the website prints, as a PDF to print or send: a big word, a big photo, a big phone number.
struct Poster: View {
    let listing: Listing, photo: Image?
    static let page = CGSize(width: 612, height: 792)   // US Letter

    var body: some View {
        VStack(spacing: 12) {
            Text("\(listing.type.label) \(listing.species)".uppercased()).font(.system(size: 64, weight: .heavy)).foregroundStyle(Color(red: 0.79, green: 0.19, blue: 0.17)).lineLimit(2).minimumScaleFactor(0.4)
            if let photo { photo.resizable().scaledToFit().frame(maxHeight: 330) }
            else { Image(systemName: "pawprint.fill").font(.system(size: 160)).foregroundStyle(Color(red: 0.79, green: 0.19, blue: 0.17)).frame(maxHeight: 330) }
            Text(listing.type == .lost ? "Have you seen me?" : "Have you seen my family?").font(.system(size: 28, weight: .bold))
            if let name = listing.pet_name, !name.isEmpty { Text(name).font(.system(size: 34, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5) }
            let looks = [listing.color, listing.sex].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
            if !looks.isEmpty { Text(looks).font(.system(size: 18)).lineLimit(2) }
            let seen = [listing.last_seen_location, listing.last_seen_at ?? ""].filter { !$0.isEmpty && $0.lowercased() != "unknown" }.joined(separator: ", ")
            if !seen.isEmpty { Text("Last seen: " + seen).font(.system(size: 18)).lineLimit(2) }
            if let r = listing.reward, !r.isEmpty { Text("Reward: \(r)").font(.system(size: 26, weight: .heavy)) }
            Spacer(minLength: 0)
            Text([listing.contact_phone, listing.contact_email].compactMap { $0 }.first { !$0.isEmpty } ?? "").font(.system(size: 44, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.4)
            Text("sighting.jaybulb.com").font(.system(size: 12)).foregroundStyle(.gray)
        }
        .multilineTextAlignment(.center).foregroundStyle(.black).padding(40).frame(width: Self.page.width, height: Self.page.height).background(.white).environment(\.colorScheme, .light)
    }

    @MainActor static func pdf(for l: Listing) async -> URL? {
        var photo: Image?
        if let u = l.photo_url.flatMap(URL.init(string:)), let (d, _) = try? await URLSession.shared.data(from: u) { photo = PlatformImage(data: d) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Poster \(l.id.uuidString.prefix(8)).pdf")
        var box = CGRect(origin: .zero, size: page), done = false
        ImageRenderer(content: Poster(listing: l, photo: photo)).render { _, draw in
            guard let c = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            c.beginPDFPage(nil); draw(c); c.endPDFPage(); c.closePDF(); done = true
        }
        return done ? url : nil
    }
}

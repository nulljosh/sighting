import CoreLocation
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct PostListingView: View {
    @Environment(ListingStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var type: ListingType = .lost
    @State private var petName = ""
    @State private var species = ""
    @State private var color = ""
    @State private var details = ""
    @State private var tagNumber = ""
    @State private var reward = ""
    @State private var sex = ""
    @State private var lastSeenAt = Date()
    @State private var finding = false
    @State private var photoTrouble = false
    @State private var lastSeenLocation = ""
    @State private var contactPhone = ""
    @State private var contactEmail = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var submitting = false

    private var canSubmit: Bool {
        !submitting && species.nilIfBlank != nil && lastSeenLocation.nilIfBlank != nil
            && (contactPhone.nilIfBlank != nil || contactEmail.nilIfBlank != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $type) {
                    ForEach(ListingType.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                Section("The pet") {
                    TextField("Name (if known)", text: $petName)
                    TextField("Species or breed", text: $species)
                    TextField("Color / markings", text: $color)
                    TextField("Ear tattoo / tag / chip #", text: $tagNumber)
                    Picker("Sex", selection: $sex) { Text("Not sure").tag(""); Text("Male").tag("Male"); Text("Female").tag("Female") }
                    TextField("Reward (optional)", text: $reward)
                    TextField("Notes", text: $details, axis: .vertical)
                }

                Section("Where") {
                    TextField(type == .lost ? "Last seen location" : "Where you found them", text: $lastSeenLocation)
                    Button(finding ? "Finding you" : "Use my location", systemImage: "location") { Task { await useMyLocation() } }.disabled(finding)
                    DatePicker("Date", selection: $lastSeenAt, in: ...Date(), displayedComponents: .date)
                }

                Section("Photo") {
                    PhotosPicker("Choose a photo", selection: $photoItem, matching: .images)
                    if photoTrouble { Text("That photo could not be read. Try another one.").font(.caption).foregroundStyle(.red) }
                    if let photoData, let image = PlatformImage(data: photoData) {
                        image.resizable().scaledToFit().frame(maxHeight: 180)
                    }
                }

                Section("Contact") {
                    TextField("Phone", text: $contactPhone)
                        .textContentType(.telephoneNumber)
                        #if os(iOS)
                        .keyboardType(.phonePad)
                        #endif
                    TextField("Email", text: $contactEmail)
                        .textContentType(.emailAddress)
                        #if os(iOS)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        #endif
                        .autocorrectionDisabled()
                    Text("At least one contact method is required.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("New Listing")
            .onChange(of: photoItem) { _, item in
                Task {
                    let raw = try? await item?.loadTransferable(type: Data.self)
                    photoData = raw.flatMap(shrunk)
                    photoTrouble = item != nil && photoData == nil
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(submitting ? "Posting…" : "Post") { Task { await submit() } }
                        .disabled(!canSubmit)
                }
            }
            .storeAlert(store)
            #if os(macOS)
            .frame(minWidth: 480, minHeight: 560)
            #endif
        }
    }

    /// Fills in the street and town, which you can still change. The post says only what the field says.
    private func useMyLocation() async {
        finding = true; defer { finding = false }
        guard await store.findMe(), let here = store.here else { store.errorMessage = "Allow Location for Sighting in Settings, then try again."; return }
        let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: here.latitude, longitude: here.longitude)).first
        let words = [p?.thoroughfare, p?.locality, p?.administrativeArea].compactMap { $0 }
        if !words.isEmpty { lastSeenLocation = words.joined(separator: ", ") }
    }

    private func submit() async {
        submitting = true
        defer { submitting = false }

        var photoURL: String?
        if let photoData {
            photoURL = await store.uploadPhoto(photoData)
            if photoURL == nil { return } // the alert says why; posting without the photo would lose it quietly
        }

        let spot = await ListingStore.geocode(lastSeenLocation)
        let ok = await store.post(NewListing(
            type: type.rawValue,
            pet_name: petName.nilIfBlank,
            species: species,
            color: color.nilIfBlank,
            description: details.nilIfBlank,
            tag_number: tagNumber.nilIfBlank,
            last_seen_location: lastSeenLocation,
            contact_phone: contactPhone.nilIfBlank,
            contact_email: contactEmail.nilIfBlank,
            photo_url: photoURL,
            reward: reward.nilIfBlank,
            sex: sex.nilIfBlank,
            last_seen_at: lastSeenAt.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()),
            lat: spot?.latitude,
            lng: spot?.longitude
        ))
        if ok { dismiss() }
    }
}

/// A JPEG no more than 1600 points a side. The iPhone's own format does not open in most browsers, and where a photo was taken stays out of it.
func shrunk(_ data: Data) -> Data? {
    guard let src = CGImageSourceCreateWithData(data as CFData, nil),
          let img = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1600] as CFDictionary) else { return nil }
    let out = NSMutableData()
    guard let to = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(to, img, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
    return CGImageDestinationFinalize(to) ? out as Data : nil
}

/// SwiftUI has no cross-platform `Image(data:)`.
func PlatformImage(data: Data) -> Image? {
    #if os(macOS)
    NSImage(data: data).map { Image(nsImage: $0) }
    #else
    UIImage(data: data).map { Image(uiImage: $0) }
    #endif
}

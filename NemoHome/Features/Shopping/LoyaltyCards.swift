import SwiftUI
import PhotosUI
import Vision
import MapKit
import CoreLocation
import UserNotifications
import WidgetKit
import CoreImage
import CoreImage.CIFilterBuiltins
import NemoCore

// MARK: - Tiles

/// Opened full screen from "Karty" at the top of the shopping tab.
struct LoyaltyCardsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LoyaltyCardsSection(inSheet: true).padding()
            }
            .background(SeaBackground())
            .navigationTitle("Věrnostní karty")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { dismiss() } }
            }
        }
    }
}

/// The cards as a tab of their own, for those who switched the shopping list off.
struct LoyaltyCardsTab: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                LoyaltyCardsSection(inSheet: true).padding().padding(.bottom, 90)
            }
            .background(SeaBackground())
            .navigationTitle("Věrnostní karty")
        }
    }
}

/// "Věrnostní karty" in the shopping tab: chips by kind of shop, pastel tiles, a + tile.
/// Tap = the card full screen for the till; long press = edit or delete.
struct LoyaltyCardsSection: View {
    @Environment(AppStore.self) private var store
    var inSheet = false
    @AppStorage("loyaltyFilter") private var filter = "all"
    @AppStorage("loyaltyOpen") private var open = true
    @State private var showing: LoyaltyCard?
    @State private var editing: LoyaltyCard?
    @State private var adding = false
    @State private var deleting: LoyaltyCard?

    private let columns = [GridItem(.adaptive(minimum: 104, maximum: 160), spacing: 10)]

    var body: some View {
        let cards = store.visibleLoyaltyCards
        let kinds = LoyaltyCard.Category.allCases.filter { kind in cards.contains { $0.kind == kind } }
        let shown = cards.filter { filter == "all" || $0.kind.rawValue == filter }
        VStack(alignment: .leading, spacing: 10) {
            if !inSheet {
            Button { withAnimation(.snappy) { open.toggle() } } label: {
                HStack {
                    SectionHeader(title: "Věrnostní karty", symbol: "wallet.pass.fill", color: Theme.brand,
                                  trailing: cards.isEmpty ? nil : "\(cards.count)")
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(open ? 0 : -90))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(open ? "Skrýt věrnostní karty" : "Ukázat věrnostní karty")
            }

            if open || inSheet {
                if kinds.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            chip("all", "Vše", "square.grid.2x2.fill", cards.count)
                            ForEach(kinds, id: \.self) { kind in
                                chip(kind.rawValue, kind.czech, kind.symbol, cards.filter { $0.kind == kind }.count)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(shown) { card in
                        LoyaltyCardTile(card: card) { showing = card }
                            .contextMenu {
                                Button { showing = card } label: { Label("Ukázat kartu", systemImage: "barcode") }
                                Button { editing = card } label: { Label("Upravit", systemImage: "pencil") }
                                Button(role: .destructive) { deleting = card } label: { Label("Smazat", systemImage: "trash") }
                            }
                    }
                    Button { adding = true } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "plus").font(.system(size: 24, weight: .semibold))
                            Text("Karta").font(.footnote.weight(.semibold))
                        }
                        .foregroundStyle(Theme.brand.readable)
                        .frame(maxWidth: .infinity, minHeight: LoyaltyCardTile.height)
                        .background {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Theme.brand.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Přidat věrnostní kartu")
                }
            }
        }
        .onChange(of: kinds) { _, now in
            if filter != "all" && !now.contains(where: { $0.rawValue == filter }) { filter = "all" }
        }
        .fullScreenCover(item: $showing) { LoyaltyCardDetail(card: $0) }
        .sheet(item: $editing) { LoyaltyCardEditor(card: $0, isNew: false) }
        .sheet(isPresented: $adding) { LoyaltyCardAdder() }
        .confirmationDialog("Smazat kartu \(deleting?.name ?? "")?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Smazat", role: .destructive) {
                if let card = deleting { withAnimation { store.deleteLoyaltyCard(card) } }
                deleting = nil
            }
        }
    }

    private func chip(_ id: String, _ title: String, _ symbol: String, _ count: Int) -> some View {
        let selected = filter == id
        return Button { withAnimation(.snappy) { filter = id } } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.caption)
                Text(title).font(.subheadline.weight(.semibold))
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(selected ? AnyShapeStyle(Theme.onSelected.opacity(0.2)) : AnyShapeStyle(Theme.inset), in: Capsule())
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(selected ? Theme.onSelected : Theme.text)
            .glass(selected ? AnyShapeStyle(Theme.selected) : AnyShapeStyle(Theme.card), in: Capsule(), solid: selected ? 1 : 0.82)
        }
        .buttonStyle(.plain)
    }
}

/// One card as a soft rounded tile in the shop's colour, with the shop's logo and the name.
struct LoyaltyCardTile: View {
    static let height: CGFloat = 128
    let card: LoyaltyCard
    let action: () -> Void

    var body: some View {
        let base = Color(hex: card.colorHex)
        Button(action: action) {
            VStack(spacing: 8) {
                CardBadge(card: card, height: 72)
                Text(card.name)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(card.needsDarkText(lightenedBy: 0.2) ? Color.black.opacity(0.85) : .white)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
                    .frame(maxHeight: .infinity)
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [base.mix(with: .white, by: 0.38), base.mix(with: .white, by: 0.18)],
                                         startPoint: .top, endPoint: .bottom))
                    .shadow(color: base.opacity(0.3), radius: 6, y: 3)
            }
            .overlay(alignment: .topTrailing) {
                if !card.isSharedWithHousehold {
                    Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.black.opacity(0.55)).padding(14)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Věrnostní karta \(card.name)")
    }
}

/// The shop's logo on a white plate as wide as it is given; a shop without a logo gets its first
/// letter in its colour.
struct CardBadge: View {
    let card: LoyaltyCard
    var height: CGFloat = 72

    var body: some View {
        RoundedRectangle(cornerRadius: height * 0.22, style: .continuous)
            .fill(.white)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay {
                if let logo = card.store?.logo {
                    Image(logo)
                        .resizable()
                        .scaledToFit()
                        .padding(height * 0.13)
                } else {
                    Text(String(card.name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                        .font(.system(size: height * 0.58, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: card.colorHex).mix(with: .black, by: 0.08))
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Full screen at the till

struct LoyaltyCardDetail: View {
    @Environment(\.dismiss) private var dismiss
    let card: LoyaltyCard
    @State private var savedBrightness: CGFloat?

    var body: some View {
        let base = Color(hex: card.colorHex)
        let ink = card.needsDarkText(lightenedBy: 0.2) ? Color.black.opacity(0.85) : .white
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    CardBadge(card: card, height: 110).frame(width: 200)
                    Text(card.name).font(.largeTitle.weight(.bold)).foregroundStyle(ink)
                    VStack(spacing: 10) {
                        if card.canDrawCode {
                            BarcodeView(card: card)
                                .frame(height: card.symbology == .qr || card.symbology == .aztec ? 220 : 130)
                        } else if let data = card.photo, let image = UIImage(data: data) {
                            Image(uiImage: image).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            Text("Ke kartě chybí kód i fotka. Přidej je v úpravách.")
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        if let code = card.code {
                            Text(code).font(.title3.monospaced().weight(.semibold)).foregroundStyle(.black)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .padding(.horizontal)

                }
                .padding(.vertical, 24)
            }
            .background(LinearGradient(colors: [base.mix(with: .white, by: 0.25), base], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2) }
                        .tint(ink)
                        .accessibilityLabel("Zavřít")
                }
            }
        }
        .clockOverPage(needsDarkText: card.needsDarkText(lightenedBy: 0.2))
        // Full brightness so the scanner at the till reads it; back to normal afterwards.
        .onAppear {
            savedBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1
        }
        .onDisappear {
            if let savedBrightness { UIScreen.main.brightness = savedBrightness }
        }
    }
}

/// Draws the card's code: EAN by hand, the rest with Core Image's generators.
struct BarcodeView: View {
    let card: LoyaltyCard

    var body: some View {
        if let code = card.code, card.symbology == .ean13 || card.symbology == .ean8, let bars = EAN.modules(code) {
            Canvas { gc, size in
                let quiet = 9.0
                let unit = size.width / (Double(bars.count) + quiet * 2)
                for (i, on) in bars.enumerated() where on {
                    let rect = CGRect(x: (quiet + Double(i)) * unit, y: 0, width: unit + 0.3, height: size.height)
                    gc.fill(Path(rect), with: .color(.black))
                }
            }
            .accessibilityLabel("Čárový kód \(code)")
        } else if let image = Self.generated(card) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("Kód karty")
        }
    }

    static func generated(_ card: LoyaltyCard) -> UIImage? {
        guard let code = card.code, let data = code.data(using: .isoLatin1) ?? code.data(using: .utf8) else { return nil }
        let output: CIImage?
        switch card.symbology {
        case .qr:
            let f = CIFilter.qrCodeGenerator(); f.message = data; f.correctionLevel = "M"; output = f.outputImage
        case .code128:
            let f = CIFilter.code128BarcodeGenerator(); f.message = data; f.quietSpace = 10; output = f.outputImage
        case .pdf417:
            let f = CIFilter.pdf417BarcodeGenerator(); f.message = data; output = f.outputImage
        case .aztec:
            let f = CIFilter.aztecCodeGenerator(); f.message = data; output = f.outputImage
        default:
            output = nil
        }
        guard let output else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

// MARK: - Adding

/// Camera or photo library first; the photo is read on the phone (barcode + shop name),
/// then the editor opens filled in.
struct LoyaltyCardAdder: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var reading = false
    @State private var draft: LoyaltyCard?

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "wallet.pass.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(Theme.brand.gradient)
                    .padding(.top, 24)
                Text("Vyfoť přední stranu karty s čárovým kódem. NEMO kód i obchod přečte přímo v telefonu.")
                    .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    .padding(.horizontal)
                if reading {
                    HStack(spacing: 10) { ProgressView(); Text("Čtu kartu… 🔍").foregroundStyle(Theme.muted) }
                }
                VStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button { showCamera = true } label: {
                            Label("Vyfotit kartu", systemImage: "camera.fill").frame(maxWidth: .infinity)
                                .foregroundStyle(Theme.accent.onFilled)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent.filled)
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Vybrat z galerie", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button("Bez fotky, jen číslo karty") { draft = LoyaltyCard(name: "") }
                        .font(.footnote)
                        .padding(.top, 4)
                }
                .controlSize(.large)
                .padding(.horizontal, 32)
                .disabled(reading)
                Spacer()
            }
            .navigationTitle("Nová karta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { image in Task { await read(image) } }.ignoresSafeArea()
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await read(image)
                    }
                    pickerItem = nil
                }
            }
            .sheet(item: $draft, onDismiss: { dismiss() }) { LoyaltyCardEditor(card: $0, isNew: true) }
        }
        .refreshesClock()
    }

    private func read(_ image: UIImage) async {
        reading = true
        let result = await CardReader.read(image)
        reading = false
        let store = LoyaltyStores.guess(in: result.texts)
        var card = LoyaltyCard(name: store?.name ?? "",
                               colorHex: store?.colorHex ?? "#5B8DEF",
                               code: result.code, symbology: result.symbology,
                               category: store?.category)
        card.photo = CardReader.photoToKeep(for: card, result: result, original: image)
        draft = card
    }
}

/// Reads a card photo on the device: barcodes and text (for the shop's name).
enum CardReader {
    struct Result: Sendable {
        var code: String?
        var symbology: LoyaltyCard.Symbology?
        var texts: [String] = []
        /// Just the barcode, cut out of the photo (JPEG), for codes the app can't redraw.
        var codeImage: Data?
    }

    /// What photo a card keeps: none when the app redraws the code itself, the cut-out code
    /// when it can't, and the whole (small) photo only when no code was found at all.
    static func photoToKeep(for card: LoyaltyCard, result: Result, original: UIImage) -> Data? {
        if card.canDrawCode { return nil }
        if let crop = result.codeImage { return crop }
        return card.code == nil ? thumbnail(original) : nil
    }

    static func read(_ image: UIImage) async -> Result {
        // Upright and at most 2000 px, so Vision's boxes match the pixels we crop.
        guard let cg = upright(image, maxSide: 2000).cgImage else { return Result() }
        let orientation = CGImagePropertyOrientation.up
        return await Task.detached(priority: .userInitiated) {
            let barcodes = VNDetectBarcodesRequest()
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["cs-CZ", "en-US"]
            let handler = VNImageRequestHandler(cgImage: cg, orientation: orientation)
            try? handler.perform([barcodes, text])
            var result = Result()
            result.texts = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            // The biggest readable code wins (cards often carry a tiny second one).
            let best = (barcodes.results ?? [])
                .filter { $0.payloadStringValue?.isEmpty == false }
                .max { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }
            if let best, let payload = best.payloadStringValue {
                result.code = payload
                result.symbology = symbology(best.symbology)
                result.codeImage = crop(cg, to: best.boundingBox)
            }
            return result
        }.value
    }

    static func symbology(_ s: VNBarcodeSymbology) -> LoyaltyCard.Symbology {
        switch s {
        case .ean13: return .ean13
        case .ean8: return .ean8
        case .code128: return .code128
        case .qr: return .qr
        case .pdf417: return .pdf417
        case .aztec: return .aztec
        default: return .other
        }
    }

    /// Cuts the code (Vision's normalised box, origin bottom-left) out of the photo with a margin.
    nonisolated static func crop(_ cg: CGImage, to box: CGRect) -> Data? {
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        var rect = CGRect(x: box.minX * w, y: (1 - box.maxY) * h, width: box.width * w, height: box.height * h)
        rect = rect.insetBy(dx: -rect.width * 0.08 - 12, dy: -rect.height * 0.15 - 12)
            .intersection(CGRect(x: 0, y: 0, width: w, height: h))
        guard !rect.isEmpty, let cut = cg.cropping(to: rect.integral) else { return nil }
        return UIImage(cgImage: cut).jpegData(compressionQuality: 0.8)
    }

    /// The photo drawn upright (camera photos are often stored sideways) and scaled down.
    static func upright(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// A small JPEG (longest side 900 px) so the card syncs quickly through iCloud.
    static func thumbnail(_ image: UIImage) -> Data? {
        let maxSide: CGFloat = 900
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return small.jpegData(compressionQuality: 0.6)
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

// MARK: - Editing

struct LoyaltyCardEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var card: LoyaltyCard
    let isNew: Bool
    @State private var pickerItem: PhotosPickerItem?
    @State private var findingPlaces = false

    private let swatches = ["#00A0E2", "#0050AA", "#E10915", "#FFB300", "#4CAF50", "#00A99D",
                            "#5B8DEF", "#9575CD", "#F06292", "#FF7E21", "#795548", "#37474F"]

    var body: some View {
        NavigationStack {
            NemoForm {
                Section {
                    HStack {
                        Spacer()
                        LoyaltyCardTile(card: card) {}
                            .frame(width: 150)
                            .allowsHitTesting(false)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                NemoSection("Karta") {
                    TextField("Obchod (např. Albert)", text: $card.name, prompt: Theme.hint("Obchod (např. Albert)"))
                        .onChange(of: card.name) { _, name in
                            guard isNew, let shop = LoyaltyStores.store(named: name) else { return }
                            card.colorHex = shop.colorHex
                            if card.category == nil { card.category = shop.category }
                        }
                    Picker("Druh obchodu", selection: Binding(get: { card.kind }, set: { card.category = $0 })) {
                        ForEach(LoyaltyCard.Category.allCases, id: \.self) { kind in
                            Label(kind.czech, systemImage: kind.symbol).tag(kind)
                        }
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(swatches, id: \.self) { hex in
                                Circle().fill(Color(hex: hex)).frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: card.colorHex == hex ? 3 : 0))
                                    .shadow(color: .black.opacity(card.colorHex == hex ? 0.3 : 0), radius: 3)
                                    .onTapGesture { card.colorHex = hex }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section {
                    TextField("Číslo karty", text: Binding(get: { card.code ?? "" }, set: { card.code = $0 }), prompt: Theme.hint("Číslo karty"))
                        .keyboardType(.asciiCapable)
                        .font(.body.monospaced())
                    Picker("Typ kódu", selection: Binding(get: { card.symbology ?? .other }, set: { card.symbology = $0 })) {
                        Text("Čárový EAN-13").tag(LoyaltyCard.Symbology.ean13)
                        Text("Čárový EAN-8").tag(LoyaltyCard.Symbology.ean8)
                        Text("Čárový Code 128").tag(LoyaltyCard.Symbology.code128)
                        Text("QR kód").tag(LoyaltyCard.Symbology.qr)
                        Text("PDF417").tag(LoyaltyCard.Symbology.pdf417)
                        Text("Aztec").tag(LoyaltyCard.Symbology.aztec)
                        Text("Jiný (ukázat fotku)").tag(LoyaltyCard.Symbology.other)
                    }
                    if card.code?.isEmpty == false && !card.canDrawCode && card.symbology != .other {
                        Text("Tohle číslo do zvoleného typu kódu nesedí. Zkontroluj ho, nebo zvol jiný typ.")
                            .font(.footnote).foregroundStyle(Theme.postponed.readable)
                    }
                } header: {
                    Text("Kód").foregroundStyle(Theme.muted)
                } footer: {
                    Text(card.code == nil ? "Kód se načte z fotky. Jde ho i opsat." : "Kód se ukáže velký a jasný pro čtečku u pokladny.").foregroundStyle(Theme.muted)
                }
                Section {
                    if card.canDrawCode {
                        BarcodeView(card: card).frame(height: card.symbology == .qr || card.symbology == .aztec ? 140 : 80)
                            .padding(.vertical, 6)
                    } else if let data = card.photo, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Načíst kód z fotky v galerii", systemImage: "barcode.viewfinder")
                    }
                } header: {
                    Text("Náhled kódu").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Kód se ukazuje překreslený digitálně, aby ho čtečka přečetla co nejlépe.").foregroundStyle(Theme.muted)
                }
                Section {
                    ForEach(card.places ?? []) { place in
                        Label(place.name, systemImage: "mappin.circle.fill")
                    }
                    .onDelete { offsets in
                        card.places?.remove(atOffsets: offsets)
                        if card.places?.isEmpty == true { card.places = nil }
                    }
                    Button { findingPlaces = true } label: {
                        Label("Vybrat pobočky v okolí", systemImage: "location.magnifyingglass")
                    }
                    .disabled(card.name.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("Připomenout u obchodu").foregroundStyle(Theme.muted)
                } footer: {
                    Text("Když přijdeš k vybrané pobočce, NEMO se zeptá, jestli nechceš použít tuhle kartu. Poloha se zjišťuje jen v telefonu.").foregroundStyle(Theme.muted)
                }
                if card.addedBy == nil || card.addedBy == store.me.id {
                    Section {
                        Toggle("Sdílet s domácností", isOn: Binding(get: { card.isSharedWithHousehold },
                                                                     set: { card.shared = $0 ? nil : false }))
                    } footer: {
                        Text(card.isSharedWithHousehold ? "Kartu uvidí všichni v domácnosti." : "Kartu uvidíš jen ty.").foregroundStyle(Theme.muted)
                    }
                }
            }
            .navigationTitle(isNew ? "Nová karta" : "Upravit kartu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        store.saveLoyaltyCard(card)
                        dismiss()
                    }
                    .disabled(card.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        let result = await CardReader.read(image)
                        if result.code != nil {
                            card.code = result.code
                            card.symbology = result.symbology
                        }
                        card.photo = CardReader.photoToKeep(for: card, result: result, original: image)
                    }
                    pickerItem = nil
                }
            }
            .sheet(isPresented: $findingPlaces) {
                NearbyStoresPicker(query: card.name, chosen: card.places ?? []) { places in
                    card.places = places.isEmpty ? nil : places
                }
            }
        }
    }
}

// MARK: - Branches nearby

/// Finds the shop's branches around you (Apple Maps search) to tick the ones you go to.
struct NearbyStoresPicker: View {
    @Environment(\.dismiss) private var dismiss
    let query: String
    @State var chosen: [LoyaltyCard.Place]
    let onDone: ([LoyaltyCard.Place]) -> Void
    @State private var found: [LoyaltyCard.Place] = []
    @State private var here: CLLocation?
    @State private var phase = Phase.loading

    enum Phase { case loading, ready, noLocation }

    var body: some View {
        NavigationStack {
            NemoList {
                switch phase {
                case .loading:
                    HStack(spacing: 10) { ProgressView(); Text("Hledám pobočky v okolí…").foregroundStyle(Theme.muted) }
                case .noLocation:
                    Text("Bez přístupu k poloze pobočky nenajdu. Povol polohu v Nastavení › NEMO home › Poloha › Při používání.")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                case .ready:
                    if found.isEmpty {
                        Text("Poblíž jsem nenašel žádnou pobočku „\(query)“.").foregroundStyle(Theme.muted)
                    }
                    ForEach(found) { place in
                        Button { toggle(place) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).foregroundStyle(.primary)
                                    if let here {
                                        Text(distanceText(place.distance(toLatitude: here.coordinate.latitude,
                                                                         longitude: here.coordinate.longitude)))
                                            .font(.caption).foregroundStyle(Theme.muted)
                                    }
                                }
                                Spacer()
                                Image(systemName: isChosen(place) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isChosen(place) ? Theme.brand : Theme.muted)
                            }
                        }
                    }
                }
                if let here, phase == .ready {
                    Section {
                        Button {
                            let place = LoyaltyCard.Place(name: "\(query) – tady", latitude: here.coordinate.latitude,
                                                          longitude: here.coordinate.longitude)
                            if !isChosen(place) { chosen.append(place) }
                        } label: {
                            Label("Přidat místo, kde právě jsem", systemImage: "location.fill")
                        }
                    }
                }
                if !chosen.isEmpty {
                    NemoSection("Vybrané") {
                        ForEach(chosen) { place in Label(place.name, systemImage: "mappin.circle.fill") }
                            .onDelete { chosen.remove(atOffsets: $0) }
                    }
                }
            }
            .navigationTitle("Pobočky \(query)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hotovo") {
                        onDone(chosen)
                        LoyaltyReminders.shared.askForNotifications()
                        dismiss()
                    }
                }
            }
            .task { await search() }
        }
    }

    private func isChosen(_ place: LoyaltyCard.Place) -> Bool { chosen.contains { $0.id == place.id } }

    private func toggle(_ place: LoyaltyCard.Place) {
        if let i = chosen.firstIndex(where: { $0.id == place.id }) { chosen.remove(at: i) } else { chosen.append(place) }
    }

    private func distanceText(_ metres: Double) -> String {
        metres < 1000 ? "\(Int(metres.rounded())) m" : String(format: "%.1f km", metres / 1000)
    }

    private func search() async {
        guard let location = await LoyaltyReminders.shared.currentLocation() else {
            phase = .noLocation
            return
        }
        here = location
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .pointOfInterest
        request.region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 15_000, longitudinalMeters: 15_000)
        let items = (try? await MKLocalSearch(request: request).start())?.mapItems ?? []
        found = items.map { item in
            let street = [item.placemark.thoroughfare, item.placemark.subThoroughfare].compactMap { $0 }.joined(separator: " ")
            let name = street.isEmpty ? (item.name ?? query) : "\(item.name ?? query), \(street)"
            return LoyaltyCard.Place(name: name, latitude: item.placemark.coordinate.latitude,
                                     longitude: item.placemark.coordinate.longitude)
        }
        .sorted { $0.distance(toLatitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            < $1.distance(toLatitude: location.coordinate.latitude, longitude: location.coordinate.longitude) }
        phase = .ready
    }
}

// MARK: - "You're at the shop" reminders

/// Location reminders for cards: iOS watches the chosen branches (at most 20, nearest first) and
/// shows "Jsi u Albertu, nechceš použít kartu?" on arrival. Only "while using" permission is needed:
/// the system does the watching, the app doesn't track you.
@MainActor
final class LoyaltyReminders: NSObject, CLLocationManagerDelegate {
    static let shared = LoyaltyReminders()
    private let manager = CLLocationManager()
    private var authorizationWaiters: [CheckedContinuation<Void, Never>] = []
    private var locationWaiters: [CheckedContinuation<CLLocation?, Never>] = []
    private static let prefix = "nemo-card-"
    private var lastSignature = ""

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    private var isAllowed: Bool {
        manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
    }

    func askForNotifications() {
        Task { _ = await NotificationScheduler.requestPermission() }
    }

    /// Asks for permission when needed, then one location fix.
    func currentLocation() async -> CLLocation? {
        if manager.authorizationStatus == .notDetermined {
            await withCheckedContinuation { continuation in
                authorizationWaiters.append(continuation)
                manager.requestWhenInUseAuthorization()
            }
        }
        guard isAllowed else { return nil }
        if let recent = manager.location, recent.timestamp.timeIntervalSinceNow > -120 { return recent }
        return await withCheckedContinuation { continuation in
            locationWaiters.append(continuation)
            manager.requestLocation()
        }
    }

    /// The lock screen shopping widget needs to know when you walk in and out of a shop, which only
    /// works with "Always" location. Then the app watches the branches itself (and sends the card
    /// reminder too); otherwise iOS fires the plain location notifications.
    var watchesShops: Bool {
        AppFeature.shopWidget.isOn && manager.authorizationStatus == .authorizedAlways
    }

    var authorizationStatus: CLAuthorizationStatus { manager.authorizationStatus }

    /// Asks for "Always" (iOS first asks "while using", then offers the upgrade).
    func requestAlways() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            manager.requestAlwaysAuthorization()
        }
    }

    /// Cards and branch names of the watched places, for region events while the app is in the background.
    private static let watchedKey = "watchedShops"
    private var watchedShops: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: Self.watchedKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: Self.watchedKey) }
    }

    /// Re-plans the place notifications for these cards (only when something changed).
    func refresh(_ cards: [LoyaltyCard]) {
        let here = manager.location?.coordinate
        let watched = isAllowed ? LoyaltyCard.placesToWatch(cards, nearLatitude: here?.latitude, longitude: here?.longitude) : []
        let monitor = watchesShops
        let signature = "\(monitor);" + watched.map { "\($0.card.id)|\($0.card.name)|\($0.place.id)" }.joined(separator: ";")
        guard signature != lastSignature else { return }
        lastSignature = signature
        // Both ways share iOS's limit of 20 places, so only one of them is used at a time.
        for region in manager.monitoredRegions where region.identifier.hasPrefix(Self.prefix) {
            manager.stopMonitoring(for: region)
        }
        var names: [String: String] = [:]
        if monitor {
            for (card, place) in watched {
                let id = Self.prefix + card.id.uuidString + "-" + place.id
                let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
                                              radius: 120, identifier: id)
                region.notifyOnEntry = true
                region.notifyOnExit = true
                names[id] = card.name
                manager.startMonitoring(for: region)
            }
        }
        watchedShops = names
        if !monitor, ShopPresence.current != nil {
            ShopPresence.current = nil
            WidgetCenter.shared.reloadAllTimelines()
        }
        Task {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard !monitor else { return }
            for (card, place) in watched {
                let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
                                              radius: 120, identifier: Self.prefix + place.id)
                region.notifyOnEntry = true
                region.notifyOnExit = false
                let trigger = UNLocationNotificationTrigger(region: region, repeats: true)
                let id = Self.prefix + card.id.uuidString + "-" + place.id
                try? await center.add(UNNotificationRequest(identifier: id, content: Self.cardReminder(card.name, cardID: card.id),
                                                            trigger: trigger))
            }
        }
    }

    private static func cardReminder(_ name: String, cardID: UUID) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "💳 Jsi u obchodu \(name)"
        content.body = "Nechceš použít věrnostní kartu? Klepni a ukážu ji."
        content.sound = .default
        content.threadIdentifier = "cards"
        content.userInfo = ["cardID": cardID.uuidString]
        return content
    }

    /// Walked into a watched shop: the lock screen widget shows the list, and the card reminder comes.
    private func entered(_ regionID: String) {
        guard let name = watchedShops[regionID] else { return }
        if let now = ShopPresence.current, now.regionID == regionID, now.isActive(at: Date()) { return }
        ShopPresence.current = ShopPresence(shopName: name, regionID: regionID, enteredAt: Date())
        WidgetCenter.shared.reloadAllTimelines()
        // "<prefix><card uuid>-<place>"
        let cardID = UUID(uuidString: String(regionID.dropFirst(Self.prefix.count).prefix(36)))
        if let cardID {
            let request = UNNotificationRequest(identifier: Self.prefix + "now-" + regionID,
                                                content: Self.cardReminder(name, cardID: cardID), trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }

    private func left(_ regionID: String) {
        let rest = ShopPresence.leaving(regionID, current: ShopPresence.current)
        guard rest != ShopPresence.current else { return }
        ShopPresence.current = rest
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Called on every walk in or out of a watched shop (iOS may relaunch the app in the background for it).
    nonisolated func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        let id = region.identifier
        Task { @MainActor in
            if state == .inside, ShopPresence.current?.regionID != id { entered(id) }
            if state == .outside, ShopPresence.current?.regionID == id { left(id) }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard manager.authorizationStatus != .notDetermined else { return }
            let waiters = authorizationWaiters
            authorizationWaiters = []
            waiters.forEach { $0.resume() }
            lastSignature = ""
            if let store = AppStore.live { refresh(AppFeature.loyaltyCards.isOn ? store.visibleLoyaltyCards : []) }
            NotificationCenter.default.post(name: .nemoLocationAuthorizationChanged, object: nil)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in
            let waiters = locationWaiters
            locationWaiters = []
            waiters.forEach { $0.resume(returning: last) }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            let waiters = locationWaiters
            locationWaiters = []
            waiters.forEach { $0.resume(returning: nil) }
        }
    }
}

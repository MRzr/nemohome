import SwiftUI
import PhotosUI
import Vision
import NemoCore

/// "Podle fotky": take or pick a photo of the room; the iPhone recognises what's in it
/// (Vision, on the device) and suggests chores for those things. With Apple Intelligence
/// it also asks the on-device model for ideas based on the photo.
struct RoomPhotoSection: View {
    @Environment(AppStore.self) private var store
    let room: Room
    let existing: [String]
    @Binding var customizing: AIChoreIdea?

    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var photo: UIImage?
    @State private var labels: [String] = []
    @State private var analysing = false
    @State private var suggester = AIRoomSuggester()

    var body: some View {
        Section {
            HStack(spacing: 12) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { showCamera = true } label: { Label("Vyfotit", systemImage: "camera") }
                        .buttonStyle(.bordered)
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Vybrat fotku", systemImage: "photo")
                }
                .buttonStyle(.bordered)
                Spacer()
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            if analysing {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Nemo si prohlíží fotku… 🔍").foregroundStyle(Theme.muted)
                }
            } else if photo != nil {
                let ideas = PhotoChoreHints.suggestions(for: labels, existing: existing)
                if ideas.isEmpty && !AIRoomSuggester.isAvailable {
                    Text("Na fotce jsem nenašel nic, k čemu bych měl nápad. Zkus vyfotit víc věcí najednou.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                ForEach(ideas) { suggestion in
                    ideaRow(AIChoreIdea(title: suggestion.title, interval: suggestion.interval))
                }
                if AIRoomSuggester.isAvailable {
                    switch suggester.phase {
                    case .loading:
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Apple Intelligence přemýšlí… ✨").foregroundStyle(Theme.muted)
                        }
                    case .ready(let more):
                        ForEach(more.filter { idea in !ideas.contains { $0.title.lowercased() == idea.title.lowercased() } }) {
                            ideaRow($0)
                        }
                    case .failed(let message):
                        Text(message).font(.footnote).foregroundStyle(Theme.muted)
                    case .idle:
                        EmptyView()
                    }
                }
            }
        } header: {
            Text("Podle fotky 📷").foregroundStyle(Theme.muted)
        } footer: {
            Text("Fotku rozpozná iPhone sám, nikam se neposílá ani neukládá.").foregroundStyle(Theme.muted)
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await analyse(image)
                }
                pickerItem = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in Task { await analyse(image) } }
                .ignoresSafeArea()
        }
    }

    private func analyse(_ image: UIImage) async {
        photo = image
        analysing = true
        labels = await PhotoRecognizer.labels(in: image)
        analysing = false
        if AIRoomSuggester.isAvailable && !labels.isEmpty {
            await suggester.suggest(room: room.name, existing: existing, seen: Array(labels.prefix(12)))
        }
    }

    private func ideaRow(_ idea: AIChoreIdea) -> some View {
        HStack {
            Button { customizing = idea } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(idea.title).foregroundStyle(.primary)
                    Text(idea.interval.czech).font(.caption).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                let task = TaskItem(kind: .home, title: idea.title, roomID: room.id,
                                    recurrence: idea.interval.rule(from: store.today), isShared: true)
                store.addTask(task, date: store.today)
            } label: {
                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.home)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Přidat \(idea.title)")
        }
    }
}

/// What's in a photo, by Apple's on-device image classifier.
enum PhotoRecognizer {
    static func labels(in image: UIImage) async -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do { try handler.perform([request]) } catch { return [] }
            return (request.results ?? [])
                .filter { $0.confidence > 0.2 }
                .sorted { $0.confidence > $1.confidence }
                .prefix(25)
                .map(\.identifier)
        }.value
    }
}

/// The camera, for "Vyfotit".
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

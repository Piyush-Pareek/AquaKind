import PhotosUI
import SwiftUI
import UIKit

/// The child's profile picture: one of the sea characters, their own photo,
/// or (if they didn't pick one) the first letter of their name.
struct AvatarView: View {
    /// "guide:<character>", "photo:<file>" or nil (see `SaveData.avatar`).
    var avatar: String?
    var name: String
    var size: CGFloat = 46
    var time: Double = 0

    var body: some View {
        ZStack {
            Circle().fill(Theme.tangerine)
            if let avatar, avatar.hasPrefix("guide:"), let kind = GuideKind(rawValue: String(avatar.dropFirst(6))) {
                Circle().fill(Theme.paleWater)
                GuideCharacterView(kind: kind, time: time, size: size * 1.05)
            } else if let avatar, avatar.hasPrefix("photo:"),
                      let image = UIImage(contentsOfFile: GameState.photosFolder.appending(path: String(avatar.dropFirst(6))).path) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(String(name.prefix(1)).uppercased())
                    .font(Theme.font(size * 0.5))
                    .foregroundStyle(Theme.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
        .accessibilityHidden(true)
    }
}

/// "Pick your picture": the four sea characters, or a photo from the iPad.
struct AvatarPicker: View {
    @Binding var avatar: String?
    var time: Double
    var scale: CGFloat = 1
    /// Its own card round it (off when it sits inside another card).
    var framed = true

    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        VStack(spacing: 12 * scale) {
            Text("Pick your picture")
                .font(Theme.font(24 * scale))
                .foregroundStyle(Theme.ink)
            HStack(spacing: 12 * scale) {
                ForEach(GuideKind.allCases) { kind in
                    let value = "guide:\(kind.rawValue)"
                    Button {
                        avatar = value
                        SoundPlayer.shared.play(.bubble, volume: 0.5)
                    } label: {
                        AvatarView(avatar: value, name: "", size: 84 * scale, time: time)
                            .overlay(Circle().strokeBorder(Theme.sunshine, lineWidth: avatar == value ? 6 : 0))
                            .scaleEffect(avatar == value ? 1.08 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(kind.name)
                    .accessibilityAddTraits(avatar == value ? .isSelected : [])
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    ZStack {
                        if let avatar, avatar.hasPrefix("photo:") {
                            AvatarView(avatar: avatar, name: "", size: 84 * scale)
                                .overlay(Circle().strokeBorder(Theme.sunshine, lineWidth: 6))
                        } else {
                            Circle().fill(.white)
                                .overlay(Circle().strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: 3, dash: [7, 5])))
                            Image(systemName: "photo.fill")
                                .font(.system(size: 28 * scale, weight: .bold))
                                .foregroundStyle(Theme.ink)
                        }
                    }
                    .frame(width: 84 * scale, height: 84 * scale)
                }
                .accessibilityLabel("Use a photo")
            }
        }
        .padding(framed ? 20 * scale : 0)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.cream.opacity(framed ? 0.92 : 0)))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.ink, lineWidth: framed ? 3 : 0))
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data),
                      let jpeg = image.preparingThumbnail(of: CGSize(width: 400, height: 400))?.jpegData(compressionQuality: 0.85)
                        ?? image.jpegData(compressionQuality: 0.85) else { return }
                let folder = GameState.photosFolder
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = "avatar-\(UUID().uuidString.prefix(8)).jpg"
                try? jpeg.write(to: folder.appending(path: file))
                avatar = "photo:\(file)"
            }
        }
    }
}

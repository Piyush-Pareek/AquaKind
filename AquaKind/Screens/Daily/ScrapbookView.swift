import SwiftUI

/// My aquarium story. Drawings, badges and new tank stages are added by
/// themselves. It stays on this iPad. Prototype: 2-Daily-17-scrapbook.
struct ScrapbookView: View {
    @Environment(GameState.self) private var game
    @State private var showNotebook = false
    /// A page opened big (tap a page), to look closely and zoom in.
    @State private var opened: ScrapOpened?

    private let columns = [GridItem(.adaptive(minimum: 200, maximum: 240), spacing: 16)]

    var body: some View {
        DailyScaffold(title: "Scrapbook", subtitle: "My aquarium story, to keep and share.", showCoins: false) {
            content
        }
        .fullScreenCover(isPresented: $showNotebook) { ScrapNotebook().featureIntro(.notebook) }
        .fullScreenCover(item: $opened) { page in
            ScrapPageViewer(page: page) { opened = nil }
        }
    }

    private var content: some View {
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        Button { showNotebook = true } label: {
                            Label("My notebook", systemImage: "book.closed.fill")
                        }
                        .buttonStyle(.chunky)
                        .guideTarget("notebookButton")
                        Spacer()
                    }

                    Text("My collection").font(Theme.font(22))
                    if game.data.scrapbook.isEmpty && colouredFish.isEmpty {
                        Text("Pages appear here as your story grows.").font(Theme.font(18, .bold))
                    }
                    LazyVGrid(columns: columns, spacing: 16) {
                        // A page for every fish the child coloured (unless the story already made one).
                        // Tap any page to open it big.
                        ForEach(colouredFish) { fish in
                            fishPage(fish)
                                .onTapGesture { opened = ScrapOpened(title: "\(fish.name), coloured by me", date: nil, picture: .fish(fish.id)) }
                        }
                        ForEach(game.data.scrapbook.reversed()) { entry in
                            page(entry)
                                .onTapGesture { opened = ScrapOpened(entry) }
                        }
                    }
                    .padding(4)

                    Text("Badges to find").font(Theme.font(22))
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(Badge.allCases.filter { !game.data.badges.contains($0) }) { badge in
                            lockedBadge(badge)
                        }
                    }
                    .padding(4)
                }
                .padding(.bottom, 20)
            }
        }
    }

    /// Coloured fish without a page of their own yet.
    private var colouredFish: [Fish] {
        let paged = Set(game.data.scrapbook.compactMap { entry -> Fish.ID? in
            if case .fish(let id) = entry.kind { return id }
            return nil
        })
        return game.data.fish.filter { !$0.isBlank && !paged.contains($0.id) }
    }

    private func fishPage(_ fish: Fish) -> some View {
        VStack(spacing: 8) {
            FishPortrait(fish: fish, width: 130).frame(height: 100)
            Text("\(fish.name), coloured by me")
                .font(Theme.font(17))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 190)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: 0xFFF6E0)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
        .rotationEffect(.degrees(1.5))
        .accessibilityElement(children: .combine)
    }

    private func page(_ entry: ScrapEntry) -> some View {
        VStack(spacing: 8) {
            Group {
                if case .fish(let id) = entry.kind, let fish = game.data.fish.first(where: { $0.id == id }) {
                    FishPortrait(fish: fish, width: 130)
                } else if case .art(let id) = entry.kind, let item = game.data.art.first(where: { $0.id == id }) {
                    TankArtPiece(item: item, height: 96)
                } else if case .photo(let file) = entry.kind,
                          let image = UIImage(contentsOfFile: GameState.photosFolder.appending(path: file).path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 180, height: 100)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    Image(systemName: entry.systemImage)
                        .font(.system(size: 46, weight: .bold))
                        .foregroundStyle(color(for: entry.kind))
                }
            }
            .frame(height: 100)
            Text(entry.shownTitle)
                .font(Theme.font(17))
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                .font(Theme.font(13, .bold))
                .foregroundStyle(Theme.ink.opacity(0.6))
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 190)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: 0xFFF6E0)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
        .rotationEffect(.degrees(Double(Int(entry.date.timeIntervalSince1970) % 5) - 2))
        .accessibilityElement(children: .combine)
    }

    private func color(for kind: ScrapEntry.Kind) -> Color {
        switch kind {
        case .milestone: Theme.sky
        case .badge: Theme.sunshine
        case .fish: Theme.coral
        case .sticker: Theme.blush
        case .photo: Theme.violet
        case .art: Theme.leaf
        }
    }

    private func lockedBadge(_ badge: Badge) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Theme.ink.opacity(0.4))
                .frame(height: 50)
            Text(badge.title).font(Theme.font(17))
            Text(badge.howTo)
                .font(Theme.font(13, .bold))
                .foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.cream.opacity(0.7)))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(Theme.ink.opacity(0.4), style: StrokeStyle(lineWidth: 2.5, dash: [8, 6])))
    }
}

/// A page opened from the Scrapbook.
struct ScrapOpened: Identifiable {
    enum Picture {
        case fish(Fish.ID), art(TankArt.ID), photo(String), symbol(String, Color)
    }
    let id = UUID()
    let title: String
    let date: Date?
    let picture: Picture

    init(title: String, date: Date?, picture: Picture) {
        self.title = title
        self.date = date
        self.picture = picture
    }

    init(_ entry: ScrapEntry) {
        title = entry.shownTitle
        date = entry.date
        switch entry.kind {
        case .fish(let id): picture = .fish(id)
        case .art(let id): picture = .art(id)
        case .photo(let file): picture = .photo(file)
        default: picture = .symbol(entry.systemImage, Theme.sky)
        }
    }
}

/// One Scrapbook page, big: pinch to zoom in, drag to look around, double-tap
/// to zoom in or back out. ✕ goes back.
struct ScrapPageViewer: View {
    let page: ScrapOpened
    var onClose: () -> Void

    @Environment(GameState.self) private var game
    @State private var zoom: CGFloat = 1
    @State private var pinchStart: CGFloat?
    @State private var offset: CGSize = .zero
    @State private var dragStart: CGSize?

    var body: some View {
        ZStack {
            Color(hex: 0xFFF6E0).ignoresSafeArea()
            GeometryReader { geo in
                picture(fit: CGSize(width: geo.size.width * 0.8, height: geo.size.height * 0.62))
                    .scaleEffect(zoom)
                    .offset(offset)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .contentShape(Rectangle())
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                if pinchStart == nil { pinchStart = zoom }
                                zoom = min(5, max(1, (pinchStart ?? 1) * value.magnification))
                            }
                            .onEnded { _ in
                                pinchStart = nil
                                if zoom < 1.05 { withAnimation(.spring(duration: 0.3)) { zoom = 1; offset = .zero } }
                            }
                            .simultaneously(with: DragGesture()
                                .onChanged { value in
                                    guard zoom > 1.01 else { return }
                                    if dragStart == nil { dragStart = offset }
                                    let start = dragStart ?? .zero
                                    offset = CGSize(width: start.width + value.translation.width,
                                                    height: start.height + value.translation.height)
                                }
                                .onEnded { _ in dragStart = nil })
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(.spring(duration: 0.35)) {
                            if zoom > 1.01 { zoom = 1; offset = .zero } else { zoom = 2.5 }
                        }
                    }
            }
            VStack(spacing: 6) {
                Text(page.title)
                    .font(Theme.font(30, .heavy))
                    .multilineTextAlignment(.center)
                if let date = page.date {
                    Text(date.formatted(date: .long, time: .omitted))
                        .font(Theme.font(17, .bold))
                        .foregroundStyle(Theme.ink.opacity(0.6))
                }
                Text("Pinch to zoom · Double-tap to zoom in or out")
                    .font(Theme.font(15, .bold))
                    .foregroundStyle(Theme.ink.opacity(0.5))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 30)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 30)
            .allowsHitTesting(false)

            GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 56, label: "Close", action: onClose)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(28)
        }
        .statusBarHidden()
    }

    @ViewBuilder
    private func picture(fit: CGSize) -> some View {
        switch page.picture {
        case .fish(let id):
            if let fish = game.data.fish.first(where: { $0.id == id }) {
                FishPortrait(fish: fish, width: min(fit.width, fit.height * 1.4))
            } else { missing }
        case .art(let id):
            if let item = game.data.art.first(where: { $0.id == id }) {
                TankArtPiece(item: item, height: min(fit.height, fit.width / CGFloat(max(0.3, item.aspect))))
            } else { missing }
        case .photo(let file):
            if let image = UIImage(contentsOfFile: GameState.photosFolder.appending(path: file).path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: fit.width, maxHeight: fit.height)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else { missing }
        case .symbol(let name, let color):
            Image(systemName: name)
                .font(.system(size: 160, weight: .bold))
                .foregroundStyle(color)
        }
    }

    private var missing: some View {
        Text("It's not in the tank any more.")
            .font(Theme.font(22, .bold))
            .foregroundStyle(Theme.ink.opacity(0.6))
    }
}

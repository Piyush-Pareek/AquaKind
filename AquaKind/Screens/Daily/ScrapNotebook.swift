import PencilKit
import SwiftUI
import UIKit

/// The Scrapbook as a real notebook: coloured pages that curl when you turn
/// them, emoji stickers and your own things, and scissors: draw any shape
/// round a picture with your finger to cut it out, then stick it anywhere.
/// Stickers can always be moved, pinched and twisted. Hold one to lock it in
/// place (hold again to unlock). Drop one on the bin to peel it off.
/// Pages turn with the arrows or a swipe on the paper, any time.
///
/// Writing is handwriting (finger or Apple Pencil, PencilKit like the Create
/// drawing page), not typing, on the page itself: a 6-year-old can scribble a
/// word or a doodle long before they can type, and it feels like a real
/// notebook. Write is its own mode (✏️ on, Done off) so a stroke never drags a
/// sticker by mistake. Sticky notes take handwriting too, and can also be
/// typed on with the iPad keyboard, for older children who like to type.
///
/// Share: send this page as a picture or the whole notebook as a PDF, with
/// the iPad's own share sheet (Messages, WhatsApp, Mail, Save to Files…).
struct ScrapNotebook: View {
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0
    @State private var showSheet = false
    @State private var showPalette = false
    @State private var cutting: StickerSource?
    /// When a sticker was last stuck on (the guide then says how to move it).
    @State private var lastPaste: Date?
    /// Writing on the page: the canvas lies over everything and stickers stay still.
    @State private var writing = false
    /// The current page's handwriting while writing (saved after every stroke).
    @State private var inkDraft = PKDrawing()
    /// Earlier versions of `inkDraft`, for Undo.
    @State private var inkUndo: [PKDrawing] = []
    @State private var inkColour: UInt32 = NotebookInk.colours[0]
    @State private var erasing = false
    /// The sticky note open big to write on, and its page.
    @State private var editingNote: (note: StickyNote, page: Int)?
    @AppStorage(GuideSettings.character) private var guideRaw = GuideKind.turtle.rawValue
    /// Sharing: "this page or all of it?".
    @State private var showShareChoice = false
    @State private var shareFile: ShareFile?

    var body: some View {
        ZStack {
            // A wooden desk
            LinearGradient(colors: [Color(hex: 0xC8935F), Color(hex: 0xA8743F)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 12) {
                toolbar
                if writing {
                    writingBar.transition(.move(edge: .top).combined(with: .opacity))
                } else if showPalette {
                    palette.transition(.move(edge: .top).combined(with: .opacity))
                }
                HStack(spacing: 10) {
                    turnButton(-1)
                    PageCurlBook(count: game.notebookPages.count, index: $page, turning: false) { i in
                        NotebookPageView(index: i,
                                         writing: writing && i == page,
                                         ink: $inkDraft,
                                         tool: inkTool,
                                         onTurn: { turn($0) },
                                         onStroke: { before in
                                             inkUndo.append(before)
                                             if inkUndo.count > 40 { inkUndo.removeFirst() }
                                         },
                                         onOpenNote: { note in
                                             withAnimation(.spring(duration: 0.3)) { editingNote = (note, i) }
                                         })
                            .environment(game)
                    }
                    // Same width either way, so handwriting (in page points) never stretches.
                    .frame(width: 900, height: showPalette || writing ? 590 : 640)
                    .shadow(color: .black.opacity(0.35), radius: 18, y: 12)
                    .overlay(alignment: .leading) { Rings().offset(x: -18) }
                    turnButton(1)
                }
                Text(writing
                     ? "✏️ Write or draw with your finger or Apple Pencil · Page \(page + 1) of \(game.notebookPages.count)"
                     : "Drag, pinch or twist a sticker · Tap a note to write on it · Drop on 🗑 to peel off · Page \(page + 1) of \(game.notebookPages.count)")
                    .font(Theme.font(16, .bold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            coach
            if showSheet { stickerSheet }
            if let source = cutting {
                CutOutView(source: source) { cut in
                    var sticker = PlacedSticker(source: source, cut: cut)
                    sticker.x = CGFloat.random(in: 0.35...0.65)
                    sticker.y = CGFloat.random(in: 0.35...0.65)
                    sticker.rotation = Double.random(in: -8...8)
                    game.paste(sticker, onPage: page)
                    cutting = nil
                    lastPaste = .now
                    SoundPlayer.shared.play(.sparkle, volume: 0.6)
                } onCancel: { cutting = nil }
                .environment(game)
                .transition(.opacity)
            }
            if let editing = editingNote {
                StickyNoteEditor(note: editing.note) { updated in
                    // A note left empty is taken off again, so pages don't fill with blank squares.
                    if updated.isEmpty {
                        game.removeStickyNote(updated.id, onPage: editing.page)
                    } else {
                        game.updateStickyNote(updated, onPage: editing.page)
                    }
                    SoundPlayer.shared.play(.sparkle, volume: 0.5)
                    withAnimation(.spring(duration: 0.3)) { editingNote = nil }
                } onDelete: {
                    game.removeStickyNote(editing.note.id, onPage: editing.page)
                    SoundPlayer.shared.play(.whoosh, volume: 0.5)
                    withAnimation(.spring(duration: 0.3)) { editingNote = nil }
                }
                .id(editing.note.id)
                .transition(.opacity)
            }
            if showShareChoice { shareChoice.transition(.opacity) }
        }
        .sheet(item: $shareFile) { file in
            ShareSheet(items: [file.url]).ignoresSafeArea()
        }
        .overlayPreferenceValue(GuideTargetKey.self) { anchors in stickersHand(anchors) }
        // Writing follows the page: turning saves nothing new (each stroke is
        // already saved) and picks up the next page's own handwriting.
        .onChange(of: page) { _, _ in if writing { loadInk() } }
        .onChange(of: inkDraft) { _, drawing in
            guard writing else { return }
            game.setNotebookInk(drawing.strokes.isEmpty ? nil : drawing.dataRepresentation(), onPage: page)
        }
        .statusBarHidden()
    }

    // MARK: Writing on the page

    private var inkTool: any PKTool {
        erasing ? PKEraserTool(.bitmap) : PKInkingTool(.pen, color: UIColor(Color(hex: inkColour)), width: 5)
    }

    private func loadInk() {
        let pages = game.notebookPages
        let current = pages.indices.contains(page) ? pages[page] : NotebookPage()
        inkDraft = current.ink.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing()
        inkUndo = []
        // Dark ink can't be seen on the night page: start with white there.
        // (And back to the dark pen on a light page, where white can't be seen.)
        if NotebookPaper.isDark(current.paper), inkColour == NotebookInk.colours[0] { inkColour = 0xFFFFFF }
        if !NotebookPaper.isDark(current.paper), inkColour == 0xFFFFFF { inkColour = NotebookInk.colours[0] }
    }

    private func startWriting() {
        loadInk()
        erasing = false
        withAnimation(.spring(duration: 0.3)) {
            showPalette = false
            writing = true
        }
        SoundPlayer.shared.play(.bubble, volume: 0.4)
    }

    private func stopWriting() {
        withAnimation(.spring(duration: 0.3)) { writing = false }
        inkUndo = []
    }

    /// Ink colours, the rubber, Undo, and the one green Done.
    private var writingBar: some View {
        HStack(spacing: 12) {
            ForEach(NotebookInk.colours, id: \.self) { c in
                InkSwatch(colour: c, isSelected: !erasing && inkColour == c) {
                    inkColour = c
                    erasing = false
                }
            }
            GlossyCircleButton(symbol: "eraser.fill", tint: Color(hex: 0xF59BB8), size: 48,
                               isSelected: erasing, label: "Rubber") { erasing = true }
            GlossyCircleButton(symbol: "arrow.uturn.backward", tint: Theme.sky, size: 48, label: "Undo") {
                guard let last = inkUndo.popLast() else { return }
                inkDraft = last
            }
            .opacity(inkUndo.isEmpty ? 0.4 : 1)
            GlossyPillButton(title: "Done", symbol: "checkmark", height: 50) { stopWriting() }
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .background(Capsule().fill(.white.opacity(0.9)))
    }

    // MARK: The guide, one step at a time

    /// What to do right now (nil when nothing needs saying).
    private func coachText(_ now: Date) -> String? {
        if cutting != nil || editingNote != nil { return nil }   // those screens have their own tips
        if showSheet { return "Tap any picture you like. Then you'll cut it out!" }
        if writing { return nil }   // the line under the page says how to write
        if let lastPaste, now.timeIntervalSince(lastPaste) < 8 {
            return "Now drag your sticker anywhere. Hold it to lock it!"
        }
        let pages = game.notebookPages
        if pages.indices.contains(page), pages[page].isBlank {
            return "Tap ✂️ Stickers to pick something, or ✏️ Write to write on the page."
        }
        return nil
    }

    private var coach: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            if let text = coachText(timeline.date) {
                GuideSpeaker(kind: GuideKind(rawValue: guideRaw) ?? .turtle, text: text,
                             time: timeline.date.timeIntervalSinceReferenceDate, talking: false, size: 80, fontSize: 18)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, 20)
                    .padding(.bottom, 40)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }

    /// A hand pointing at Stickers while the page is empty.
    private func stickersHand(_ anchors: [String: Anchor<CGRect>]) -> some View {
            GeometryReader { proxy in
                if !showSheet, cutting == nil, !writing, editingNote == nil,
                   lastPaste == nil || Date.now.timeIntervalSince(lastPaste!) >= 8,
                   game.notebookPages.indices.contains(page), game.notebookPages[page].isBlank,
                   let a = anchors["stickers"] {
                    let r = proxy[a]
                    TimelineView(.animation) { tl in
                        PointingHand(direction: .up, size: 48, time: tl.date.timeIntervalSinceReferenceDate)
                            .position(x: r.midX, y: r.maxY + 46)
                    }
                }
            }
            .allowsHitTesting(false)
    }

    private func turn(_ delta: Int) {
        let next = page + delta
        guard next >= 0, next < game.notebookPages.count else { return }
        page = next
        SoundPlayer.shared.play(.whoosh, volume: 0.3)
    }

    private func turnButton(_ delta: Int) -> some View {
        let can = delta < 0 ? page > 0 : page < game.notebookPages.count - 1
        return Button { turn(delta) } label: {
            Image(systemName: delta < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 56, height: 56)
                .background(Circle().fill(.white))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .opacity(can ? 1 : 0.3)
        .disabled(!can)
        .accessibilityLabel(delta < 0 ? "Previous page" : "Next page")
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            Button { dismiss() } label: { Label("Back", systemImage: "chevron.backward") }
                .buttonStyle(NotebookToolStyle())
            Spacer(minLength: 8)
            Text("📓 My Notebook").font(Theme.font(30)).foregroundStyle(.white).shadow(color: Theme.ink, radius: 0, x: 2, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            // "Colour", not "Page colour": two more buttons (Write, Note) now share this row.
            Button {
                if writing { stopWriting() }
                withAnimation(.spring(duration: 0.3)) { showPalette.toggle() }
            } label: { Label("Colour", systemImage: "paintpalette.fill") }
                .buttonStyle(NotebookToolStyle())
            Button {
                game.addNotebookPage()
                page = game.notebookPages.count - 1
                SoundPlayer.shared.play(.whoosh, volume: 0.5)
            } label: { Label("New page", systemImage: "plus") }
                .buttonStyle(NotebookToolStyle())
            Button { writing ? stopWriting() : startWriting() } label: { Label("Write", systemImage: "pencil.tip") }
                .buttonStyle(NotebookToolStyle(selected: writing))
                .accessibilityAddTraits(writing ? .isSelected : [])
            Button {
                if writing { stopWriting() }
                if let note = game.addStickyNote(onPage: page) {
                    SoundPlayer.shared.play(.bubble, volume: 0.5)
                    withAnimation(.spring(duration: 0.3)) { editingNote = (note, page) }
                }
            } label: { Label("Note", systemImage: "note.text") }
                .buttonStyle(NotebookToolStyle())
            Button {
                if writing { stopWriting() }
                showPalette = false
                withAnimation(.spring(duration: 0.3)) { showShareChoice = true }
            } label: { Label("Share", systemImage: "square.and.arrow.up") }
                .buttonStyle(NotebookToolStyle())
                .accessibilityHint("Send this page or the whole notebook")
            Button {
                if writing { stopWriting() }
                withAnimation { showSheet = true }
            } label: { Label("Stickers", systemImage: "scissors") }
                .buttonStyle(NotebookToolStyle(primary: true))
                .guideTarget("stickers")
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
    }

    // MARK: Sharing

    /// Send this page, or the whole notebook.
    private var shareChoice: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture { showShareChoice = false }
            VStack(spacing: 16) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 40, weight: .bold))
                Text("Share the notebook").font(Theme.font(30))
                Text("It goes out with the iPad's share sheet: Messages, WhatsApp, Mail, Save to Files…")
                    .font(Theme.font(16, .bold)).foregroundStyle(Theme.ink.opacity(0.7))
                    .multilineTextAlignment(.center)
                Button("🖼  This page (a picture)") { share(allPages: false) }
                    .buttonStyle(.chunky)
                Button("📓  The whole notebook (a PDF)") { share(allPages: true) }
                    .buttonStyle(.chunky)
                Button("Not now") { showShareChoice = false }
                    .buttonStyle(.chunkySecondary)
            }
            .foregroundStyle(Theme.ink)
            .padding(30)
            .frame(maxWidth: 520)
            .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.outline))
        }
    }

    /// The notebook page size (the same as on screen, so nothing moves).
    private static let shareSize = CGSize(width: 900, height: 640)

    /// One page as a picture, exactly as it looks (without the bin or tips).
    private func pageImage(_ i: Int) -> UIImage? {
        let view = NotebookPageView(index: i, ink: .constant(PKDrawing()), tool: PKInkingTool(.pen),
                                    onTurn: { _ in }, onStroke: { _ in }, onOpenNote: { _ in }, forShare: true)
            .environment(game)
            .environment(\.displayScale, 2)
            .frame(width: Self.shareSize.width, height: Self.shareSize.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.uiImage
    }

    private func share(allPages: Bool) {
        showShareChoice = false
        let folder = FileManager.default.temporaryDirectory.appending(path: "NotebookShare", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "\(game.childName)'s notebook"
        if allPages {
            let images = game.notebookPages.indices.compactMap { pageImage($0) }
            guard !images.isEmpty else { return }
            let bounds = CGRect(origin: .zero, size: Self.shareSize)
            let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
                for image in images {
                    context.beginPage()
                    image.draw(in: bounds)
                }
            }
            let url = folder.appending(path: "\(name).pdf")
            guard (try? data.write(to: url)) != nil else { return }
            shareFile = ShareFile(url: url)
        } else {
            guard let data = pageImage(page)?.pngData() else { return }
            let url = folder.appending(path: "\(name) - page \(page + 1).png")
            guard (try? data.write(to: url)) != nil else { return }
            shareFile = ShareFile(url: url)
        }
    }

    /// Pick this page's colour.
    private var palette: some View {
        let current = game.notebookPages.indices.contains(page) ? game.notebookPages[page].paper : 0
        return HStack(spacing: 14) {
            ForEach(NotebookPaper.colours.indices, id: \.self) { i in
                Button {
                    game.setNotebookPaper(i, onPage: page)
                    SoundPlayer.shared.play(.bubble, volume: 0.4)
                } label: {
                    Circle().fill(Color(hex: NotebookPaper.colours[i]))
                        .frame(width: 44, height: 44)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
                        .padding(3)
                        .overlay(Circle().strokeBorder(Theme.sunshine, lineWidth: i == current % NotebookPaper.colours.count ? 5 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Page colour \(i + 1)")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 8)
        .background(Capsule().fill(.white.opacity(0.9)))
    }

    // MARK: Sticker sheet: my things + emoji shelves

    @State private var shelf = StickerCatalog.shelves[0].name

    private var stickerSheet: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { withAnimation { showSheet = false } }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("✂️ Pick something to cut out").font(Theme.font(24))
                    Spacer()
                    Button { withAnimation { showSheet = false } } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 30)).frame(width: 44, height: 44) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close")
                }
                if !game.stickerSheet.isEmpty {
                    Text("My creations").font(Theme.font(18))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(game.stickerSheet.enumerated()), id: \.offset) { _, source in
                                sheetItem(source, size: 104)
                            }
                        }
                        .padding(4)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(StickerCatalog.shelves) { s in
                            Button { shelf = s.name } label: {
                                Text("\(s.icon) \(s.name)")
                                    .font(Theme.font(16, .bold))
                                    .foregroundStyle(Theme.ink)
                                    .padding(.horizontal, 14)
                                    .frame(height: 42)
                                    .background(Capsule().fill(shelf == s.name ? Theme.sunshine : .white))
                                    .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                }
                let emojis = StickerCatalog.shelves.first { $0.name == shelf }?.emojis ?? []
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10)], spacing: 10) {
                        ForEach(emojis, id: \.self) { e in sheetItem(.emoji(e), size: 76) }
                    }
                    .padding(4)
                }
                .frame(height: 250)
            }
            .foregroundStyle(Theme.ink)
            .padding(24)
            .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.cream))
            .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(Theme.ink, lineWidth: 4))
            .padding(30)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func sheetItem(_ source: StickerSource, size: CGFloat) -> some View {
        Button {
            showSheet = false
            withAnimation { cutting = source }
        } label: {
            StickerArt(source: source)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: 16).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [6, 5])))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - One page

private struct NotebookPageView: View {
    let index: Int
    /// Writing on this page now: the canvas lies over everything.
    var writing = false
    /// The handwriting being written (only used while `writing`).
    var ink: Binding<PKDrawing>
    var tool: any PKTool
    /// Swipe on the paper (not on a sticker) to turn: −1 back, +1 on.
    var onTurn: (Int) -> Void
    /// After each stroke, with the drawing from before it (for Undo).
    var onStroke: (PKDrawing) -> Void
    /// A sticky note was tapped: open it big to write on.
    var onOpenNote: (StickyNote) -> Void
    /// Drawn for sharing: just the page, no bin and no tips.
    var forShare = false
    @Environment(GameState.self) private var game

    var body: some View {
        GeometryReader { geo in
            let page = game.notebookPages.indices.contains(index) ? game.notebookPages[index] : NotebookPage()
            let dark = NotebookPaper.isDark(page.paper)
            ZStack {
                PaperView(colour: page.paper, number: index + 1)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                        guard abs(v.translation.width) > 120, abs(v.translation.width) > abs(v.translation.height) else { return }
                        onTurn(v.translation.width < 0 ? 1 : -1)
                    })
                if forShare {
                    EmptyView()
                } else if page.isBlank && !writing {
                    Text("Tap ✂️ Stickers to cut something out,\n✏️ Write to write, or 🗒 Note for a sticky note!")
                        .font(Theme.font(22, .bold)).multilineTextAlignment(.center)
                        .foregroundStyle((dark ? Color.white : Theme.ink).opacity(0.4))
                        .allowsHitTesting(false)
                } else if !page.stickers.isEmpty || !page.stickyNotes.isEmpty {
                    // The bin: drop a sticker here to peel it off.
                    Text("🗑")
                        .font(.system(size: 40))
                        .frame(width: 76, height: 76)
                        .background(Circle().fill(.white.opacity(0.7)))
                        .overlay(Circle().strokeBorder(Theme.ink.opacity(0.3), style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                        .position(x: geo.size.width - 60, y: geo.size.height - 60)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                ForEach(page.stickers) { sticker in
                    PlacedStickerView(sticker: sticker, page: index, size: geo.size)
                }
                ForEach(page.stickyNotes) { note in
                    PlacedNoteView(note: note, page: index, size: geo.size) { onOpenNote(note) }
                }
                // Handwriting lies on top of everything, like real ink. While
                // writing it's a live canvas that takes every touch; otherwise
                // just a picture of it that lets touches through to stickers.
                if writing {
                    PaintCanvas(drawing: ink, tool: tool, onStroke: onStroke)
                } else {
                    InkLayer(data: page.ink, size: geo.size).equatable()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

/// A file to send with the share sheet.
private struct ShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

/// The iPad's own share sheet (Messages, WhatsApp, Mail, Save to Files…).
private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Handwriting drawn as a still picture (cheap: only redrawn when it changes).
private struct InkLayer: View, Equatable {
    let data: Data?
    /// The area the strokes were written in (page or note points).
    let size: CGSize
    @Environment(\.displayScale) private var displayScale

    static func == (a: InkLayer, b: InkLayer) -> Bool { a.data == b.data && a.size == b.size }

    var body: some View {
        if let image = Self.render(data, size: size, scale: displayScale) {
            Image(uiImage: image).resizable().frame(width: size.width, height: size.height)
        }
    }

    static func render(_ data: Data?, size: CGSize, scale: CGFloat) -> UIImage? {
        guard let data, size.width > 0, size.height > 0,
              let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty else { return nil }
        var image: UIImage?
        // Light, so PencilKit keeps the colours as picked (it inverts them in dark mode).
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: CGRect(origin: .zero, size: size), scale: scale)
        }
        return image
    }
}

/// Ink colours for writing (dark first: the usual pen).
enum NotebookInk {
    static let colours: [UInt32] = [0x0B3954, 0xE5484D, 0x2F7DE1, 0x2FA84F, 0x8E5BE8, 0xFF8A1F, 0xFFFFFF]
}

/// A round blob of ink colour to pick.
private struct InkSwatch: View {
    let colour: UInt32
    let isSelected: Bool
    var size: CGFloat = 40
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle().fill(Color(hex: colour))
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(Theme.ink.opacity(0.35), lineWidth: 2))
                .padding(3)
                .overlay(Circle().strokeBorder(Theme.sunshine, lineWidth: isSelected ? 4 : 0))
                .scaleEffect(isSelected ? 1.1 : 1)
        }
        .buttonStyle(SquishStyle())
        .animation(.spring(duration: 0.25), value: isSelected)
        .accessibilityLabel("Ink colour")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Sticky notes

/// The size of a note's square while writing on it; on the page it's the same
/// note shrunk down, so handwriting and typed words look exactly alike.
private enum StickyLayout {
    static let box: CGFloat = 400
    static let onPage: CGFloat = 170
    static let inset: CGFloat = 30
    static let font = Theme.font(34, .bold)
}

/// The note's paper: a coloured square, a slight curl of shadow and a bit of tape.
private struct StickyPaper: View {
    let colour: Int

    var body: some View {
        let tint = Color(hex: StickyNote.colour(colour))
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(LinearGradient(colors: [tint, tint.mix(with: .black, by: 0.06)], startPoint: .top, endPoint: .bottomTrailing))
            .shadow(color: .black.opacity(0.25), radius: 8, x: 3, y: 8)
            .overlay(alignment: .top) {
                Rectangle().fill(.white.opacity(0.6)).frame(width: 120, height: 34)
                    .rotationEffect(.degrees(-4)).offset(y: -14)
            }
    }
}

/// A note as it looks: paper, typed words, then handwriting on top.
private struct StickyNoteFace: View, Equatable {
    let note: StickyNote

    var body: some View {
        ZStack(alignment: .topLeading) {
            StickyPaper(colour: note.colour)
            if let text = note.text, !text.isEmpty {
                Text(text)
                    .font(StickyLayout.font).foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .padding(StickyLayout.inset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            InkLayer(data: note.ink, size: CGSize(width: StickyLayout.box, height: StickyLayout.box)).equatable()
        }
        .frame(width: StickyLayout.box, height: StickyLayout.box)
    }
}

/// A sticky note on the page: drag to move it, drop on the bin to take it
/// off, tap to open it big and write on it.
private struct PlacedNoteView: View {
    let note: StickyNote
    let page: Int
    let size: CGSize
    var onOpen: () -> Void
    @Environment(GameState.self) private var game
    @GestureState private var drag: CGSize = .zero

    var body: some View {
        StickyNoteFace(note: note).equatable()
            .scaleEffect(StickyLayout.onPage / StickyLayout.box)
            .frame(width: StickyLayout.onPage, height: StickyLayout.onPage)
            .contentShape(Rectangle())
            .rotationEffect(.degrees(note.rotation))
            .position(x: note.x * size.width + drag.width, y: note.y * size.height + drag.height)
            .onTapGesture { onOpen() }
            .gesture(
                DragGesture().updating($drag) { v, s, _ in s = v.translation }
                    .onEnded { v in
                        let x = note.x + v.translation.width / size.width
                        let y = note.y + v.translation.height / size.height
                        // Dropped on the bin (bottom-right corner), like a sticker.
                        if x * size.width > size.width - 110 && y * size.height > size.height - 110 {
                            game.removeStickyNote(note.id, onPage: page)
                            SoundPlayer.shared.play(.whoosh, volume: 0.5)
                            return
                        }
                        game.moveStickyNote(note.id, onPage: page, x: x, y: y)
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(note.text.map { "Sticky note: \($0)" } ?? "Sticky note")
            .accessibilityHint("Tap to write on it. Drag to move it.")
            .accessibilityAddTraits(.isButton)
    }
}

/// A sticky note open big: write on it with a finger or Apple Pencil, or
/// switch to the keyboard and type. Typed words sit under the handwriting, so
/// a child can type a sentence and then draw on it. Done keeps it.
private struct StickyNoteEditor: View {
    var onDone: (StickyNote) -> Void
    var onDelete: () -> Void
    private let original: StickyNote
    @State private var drawing: PKDrawing
    @State private var undo: [PKDrawing] = []
    @State private var text: String
    @State private var colour: Int
    @State private var typing = false
    @State private var inkColour: UInt32 = NotebookInk.colours[0]
    @State private var erasing = false
    @FocusState private var focused: Bool

    init(note: StickyNote, onDone: @escaping (StickyNote) -> Void, onDelete: @escaping () -> Void) {
        self.original = note
        self.onDone = onDone
        self.onDelete = onDelete
        _drawing = State(initialValue: note.ink.flatMap { try? PKDrawing(data: $0) } ?? PKDrawing())
        _text = State(initialValue: note.text ?? "")
        _colour = State(initialValue: note.colour)
    }

    private var tool: any PKTool {
        erasing ? PKEraserTool(.bitmap) : PKInkingTool(.pen, color: UIColor(Color(hex: inkColour)), width: 6)
    }

    var body: some View {
        let box = StickyLayout.box
        ZStack(alignment: .top) {
            Color.black.opacity(0.55).ignoresSafeArea().onTapGesture { finish() }
            // At the top, beside its tools, so the keyboard never covers the note.
            HStack(alignment: .top, spacing: 30) {
                ZStack(alignment: .topLeading) {
                    StickyPaper(colour: colour)
                    // Handwriting: live while writing; still (and untouchable) while typing.
                    PaintCanvas(drawing: $drawing, tool: tool, drawingEnabled: !typing, onStroke: { before in
                        undo.append(before)
                        if undo.count > 40 { undo.removeFirst() }
                    })
                    .allowsHitTesting(!typing)
                    if typing {
                        TextField("Type here…", text: $text, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(StickyLayout.font).foregroundStyle(Theme.ink)
                            .focused($focused)
                            .padding(StickyLayout.inset)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    } else if !text.isEmpty {
                        // Shown above the canvas but lets strokes through to it.
                        Text(text)
                            .font(StickyLayout.font).foregroundStyle(Theme.ink)
                            .minimumScaleFactor(0.5)
                            .padding(StickyLayout.inset)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: box, height: box)
                .rotationEffect(.degrees(original.rotation / 2))
                tools
            }
            .padding(.top, 36)
        }
        .ignoresSafeArea(.keyboard)
    }

    /// Write or type, ink, rubber, Undo, note colour, bin, and Done.
    private var tools: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                GlossyCircleButton(symbol: "pencil.tip", tint: Theme.sky, size: 64, caption: "Write",
                                   isSelected: !typing, label: "Write") {
                    typing = false
                    focused = false
                }
                GlossyCircleButton(symbol: "keyboard", tint: Color(hex: 0x8E5BE8), size: 64, caption: "Type",
                                   isSelected: typing, label: "Type") {
                    typing = true
                    focused = true
                }
            }
            if !typing {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(48), spacing: 8), count: 4), alignment: .leading, spacing: 8) {
                    ForEach(NotebookInk.colours, id: \.self) { c in
                        InkSwatch(colour: c, isSelected: !erasing && inkColour == c) {
                            inkColour = c
                            erasing = false
                        }
                    }
                }
                HStack(spacing: 16) {
                    GlossyCircleButton(symbol: "eraser.fill", tint: Color(hex: 0xF59BB8), size: 52,
                                       isSelected: erasing, label: "Rubber") { erasing = true }
                    GlossyCircleButton(symbol: "arrow.uturn.backward", tint: Theme.sky, size: 52, label: "Undo") {
                        guard let last = undo.popLast() else { return }
                        drawing = last
                    }
                    .opacity(undo.isEmpty ? 0.4 : 1)
                }
            }
            // The note's own colour.
            HStack(spacing: 10) {
                ForEach(StickyNote.colours.indices, id: \.self) { i in
                    Button { colour = i } label: {
                        RoundedRectangle(cornerRadius: 6).fill(Color(hex: StickyNote.colours[i]))
                            .frame(width: 40, height: 40)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.ink.opacity(0.35), lineWidth: 2))
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.sunshine, lineWidth: i == colour ? 4 : 0))
                    }
                    .buttonStyle(SquishStyle())
                    .accessibilityLabel("Note colour \(i + 1)")
                }
            }
            HStack(spacing: 16) {
                GlossyCircleButton(symbol: "trash.fill", tint: Color(hex: 0xF0506E), size: 52, label: "Take the note off") {
                    onDelete()
                }
                GlossyPillButton(title: "Done", symbol: "checkmark", height: 58) { finish() }
            }
        }
        .frame(width: 260, alignment: .leading)
    }

    private func finish() {
        focused = false
        var note = original
        note.ink = drawing.strokes.isEmpty ? nil : drawing.dataRepresentation()
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        note.text = words.isEmpty ? nil : text
        note.colour = colour
        onDone(note)
    }
}

/// Plain coloured paper with a soft shadow near the spine and the page number.
private struct PaperView: View {
    let colour: Int
    let number: Int

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: NotebookPaper.colour(colour))))
            // A soft shadow near the spine
            ctx.fill(Path(CGRect(x: 0, y: 0, width: 30, height: size.height)),
                     with: .linearGradient(Gradient(colors: [.black.opacity(0.12), .clear]), startPoint: .zero, endPoint: CGPoint(x: 30, y: 0)))
            let ink = NotebookPaper.isDark(colour) ? Color.white : Theme.ink
            ctx.draw(Text("\(number)").font(Theme.font(18, .bold)).foregroundColor(ink.opacity(0.4)),
                     at: CGPoint(x: size.width - 40, y: size.height - 30))
        }
    }
}

/// The spiral rings down the side of the notebook.
private struct Rings: View {
    var body: some View {
        VStack(spacing: 30) {
            ForEach(0..<14, id: \.self) { _ in
                Capsule().stroke(LinearGradient(colors: [Color(hex: 0xE8E8E8), Color(hex: 0x8A8A8A)], startPoint: .top, endPoint: .bottom), lineWidth: 6)
                    .frame(width: 44, height: 16)
            }
        }
    }
}

/// A sticker on the page: drag, pinch and twist it any time; hold it to
/// lock (it then stays put) or unlock; drop it on the bin to peel it off.
private struct PlacedStickerView: View {
    let sticker: PlacedSticker
    let page: Int
    let size: CGSize
    @Environment(GameState.self) private var game
    @GestureState private var drag: CGSize = .zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var twist: Angle = .zero
    @State private var lockBump = 0

    var body: some View {
        let base: CGFloat = 190
        StickerArt(source: sticker.source)
            .frame(width: base, height: base)
            .clipShape(CutShape(points: sticker.cut))
            .background(CutShape(points: sticker.cut).stroke(.white, lineWidth: 10))   // the white sticker edge
            .shadow(color: .black.opacity(0.25), radius: 4, x: 2, y: 4)
            .overlay(alignment: .top) {
                // A strip of tape
                Rectangle().fill(Color(hex: 0xFFF3B0).opacity(0.75)).frame(width: 70, height: 22).rotationEffect(.degrees(-6)).offset(y: -6)
            }
            .overlay(alignment: .topTrailing) {
                if sticker.isLocked {
                    Text("🔒").font(.system(size: 26))
                        .padding(4)
                        .background(Circle().fill(.white))
                        .offset(x: 6, y: -6)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .scaleEffect(sticker.scale * pinch)
            .rotationEffect(.degrees(sticker.rotation) + twist)
            .position(x: sticker.x * size.width + drag.width, y: sticker.y * size.height + drag.height)
            .gesture(moveGesture, including: sticker.isLocked ? .none : .all)
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                let locked = game.toggleStickerLock(sticker.id, onPage: page)
                lockBump += 1
                SoundPlayer.shared.play(locked ? .glass : .bubble, volume: 0.5)
            })
            .sensoryFeedback(.impact(weight: .medium), trigger: lockBump)
            .animation(.spring(duration: 0.3), value: sticker.isLocked)
            .accessibilityLabel(sticker.isLocked ? "Locked sticker" : "Sticker")
            .accessibilityHint("Hold to lock or unlock")
    }

    private var moveGesture: some Gesture {
        SimultaneousGesture(
            DragGesture().updating($drag) { v, s, _ in s = v.translation }
                .onEnded { v in
                    let x = sticker.x + v.translation.width / size.width
                    let y = sticker.y + v.translation.height / size.height
                    // Dropped on the bin (bottom-right corner): peel it off.
                    if x * size.width > size.width - 110 && y * size.height > size.height - 110 {
                        game.peelSticker(sticker.id, onPage: page)
                        SoundPlayer.shared.play(.whoosh, volume: 0.5)
                        return
                    }
                    game.moveSticker(sticker.id, onPage: page, x: x, y: y, scale: sticker.scale, rotation: sticker.rotation)
                },
            SimultaneousGesture(
                MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }
                    .onEnded { v in
                        game.moveSticker(sticker.id, onPage: page, x: sticker.x, y: sticker.y,
                                         scale: sticker.scale * v.magnification, rotation: sticker.rotation)
                    },
                RotateGesture().updating($twist) { v, s, _ in s = v.rotation }
                    .onEnded { v in
                        game.moveSticker(sticker.id, onPage: page, x: sticker.x, y: sticker.y,
                                         scale: sticker.scale, rotation: sticker.rotation + v.rotation.degrees)
                    }
            )
        )
    }
}

/// The shape the child cut (0…1 points), or a circle for a quick cut.
nonisolated struct CutShape: Shape {
    var points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        guard points.count > 2 else { return Path(ellipseIn: rect.insetBy(dx: 6, dy: 6)) }
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + points[0].x * rect.width, y: rect.minY + points[0].y * rect.height))
        for q in points.dropFirst() { p.addLine(to: CGPoint(x: rect.minX + q.x * rect.width, y: rect.minY + q.y * rect.height)) }
        p.closeSubpath()
        return p
    }
}

/// What a sticker shows.
struct StickerArt: View {
    let source: StickerSource
    @Environment(GameState.self) private var game

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                switch source {
                case .emoji(let e):
                    Text(e).font(.system(size: s * 0.7))
                case .photo(let file):
                    if let image = UIImage(contentsOfFile: GameState.photosFolder.appending(path: file).path) {
                        Image(uiImage: image).resizable().scaledToFill().frame(width: s, height: s).clipped()
                    } else {
                        Text("📷").font(.system(size: s * 0.6))
                    }
                case .fish(let id):
                    if let fish = game.data.fish.first(where: { $0.id == id }) {
                        ZStack {
                            Circle().fill(Theme.waterTop.opacity(0.6))
                            FishPortrait(fish: fish, width: s * 0.82)
                        }
                    } else {
                        Text("🐟").font(.system(size: s * 0.6))
                    }
                case .badge(let badge):
                    ZStack {
                        Circle().fill(Theme.sunshine)
                        Image(systemName: badge.systemImage).font(.system(size: s * 0.4, weight: .bold)).foregroundStyle(Theme.ink)
                    }
                    .padding(s * 0.06)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - Cutting with scissors

/// Draw any shape you like round the picture with your finger: the scissors
/// follow, and when you lift your finger the shape closes by itself and the
/// sticker pops out. Too small? Just try again. Or use the quick circle.
private struct CutOutView: View {
    let source: StickerSource
    var onDone: ([CGPoint]) -> Void
    var onCancel: () -> Void
    @State private var path: [CGPoint] = []
    @State private var finger: CGPoint?
    @State private var popped: [CGPoint]?
    @State private var lastSnip = Date.distantPast
    @State private var hint = "Draw any shape round it with your finger ✂️"
    private let box: CGFloat = 440

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text(hint).font(Theme.font(26)).foregroundStyle(.white)
                ZStack {
                    // The sticker sheet
                    RoundedRectangle(cornerRadius: 26).fill(.white)
                    StickerArt(source: source).frame(width: box * 0.8, height: box * 0.8)
                        .allowsHitTesting(false)
                    // Outside the cut fades, so the child sees what they'll get.
                    if path.count > 2 {
                        Rectangle().fill(.black.opacity(0.35))
                            .mask {
                                Rectangle()
                                    .overlay(CutShape(points: normalised).blendMode(.destinationOut))
                                    .compositingGroup()
                            }
                            .allowsHitTesting(false)
                    }
                    // The cut so far, and a dotted line back to the start.
                    Path { p in
                        guard let first = path.first else { return }
                        p.move(to: first)
                        for q in path.dropFirst() { p.addLine(to: q) }
                    }
                    .stroke(Theme.alertRed, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    if let first = path.first, let last = path.last, path.count > 2 {
                        Path { p in p.move(to: last); p.addLine(to: first) }
                            .stroke(Theme.alertRed.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [6, 8]))
                    }
                    if let finger {
                        Text("✂️").font(.system(size: 56)).rotationEffect(.degrees(-45)).position(x: finger.x + 20, y: finger.y - 20)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: box, height: box)
                .contentShape(Rectangle())
                .scaleEffect(popped == nil ? 1 : 1.08)
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .local)
                        .onChanged { v in
                            guard popped == nil else { return }
                            let p = CGPoint(x: min(box, max(0, v.location.x)), y: min(box, max(0, v.location.y)))
                            if path.isEmpty || v.translation == .zero && finger == nil { path = [p] }
                            finger = p
                            if let last = path.last, hypot(last.x - p.x, last.y - p.y) < 5 { return }
                            path.append(p)
                            if Date.now.timeIntervalSince(lastSnip) > 0.25 {
                                lastSnip = .now
                                SoundPlayer.shared.play(.chomp, volume: 0.25)
                            }
                        }
                        .onEnded { _ in finishCut() }
                )
                HStack(spacing: 14) {
                    Button("Cancel") { onCancel() }.buttonStyle(NotebookToolStyle())
                    Button("Start again") { reset() }
                        .buttonStyle(NotebookToolStyle())
                    Button { pop([]) } label: { Label("Quick cut (circle)", systemImage: "circle.dashed") }
                        .buttonStyle(NotebookToolStyle(primary: true))
                }
            }
        }
    }

    private var normalised: [CGPoint] {
        path.map { CGPoint(x: min(1, max(0, $0.x / box)), y: min(1, max(0, $0.y / box))) }
    }

    private func reset() {
        path = []
        finger = nil
        hint = "Draw any shape round it with your finger ✂️"
    }

    /// Any shape is fine: it closes by itself. Only a tiny scribble is refused.
    private func finishCut() {
        finger = nil
        guard path.count >= 6 else {
            path = []
            hint = "Keep your finger down and draw round it ✂️"
            return
        }
        let xs = path.map(\.x), ys = path.map(\.y)
        let wide = ((xs.max() ?? 0) - (xs.min() ?? 0)) / box
        let tall = ((ys.max() ?? 0) - (ys.min() ?? 0)) / box
        guard wide > 0.12, tall > 0.12 else {
            path = []
            hint = "Make it a bit bigger! ✂️"
            return
        }
        pop(normalised)
    }

    private func pop(_ shape: [CGPoint]) {
        withAnimation(.spring(duration: 0.35)) { popped = shape }
        SoundPlayer.shared.play(.yay, volume: 0.5)
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            onDone(shape)
        }
    }
}

// MARK: - Page curl

/// Pages that curl like paper when you turn them (UIKit's page curl).
private struct PageCurlBook<Page: View>: UIViewControllerRepresentable {
    var count: Int
    @Binding var index: Int
    /// Off while moving stickers, so dragging a sticker doesn't turn the page.
    var turning: Bool
    var page: (Int) -> Page

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let pvc = UIPageViewController(transitionStyle: .pageCurl, navigationOrientation: .horizontal, options: nil)
        pvc.dataSource = context.coordinator
        pvc.delegate = context.coordinator
        pvc.isDoubleSided = false
        pvc.setViewControllers([context.coordinator.host(index)], direction: .forward, animated: false)
        return pvc
    }

    func updateUIViewController(_ pvc: UIPageViewController, context: Context) {
        context.coordinator.parent = self
        for g in pvc.gestureRecognizers { g.isEnabled = turning }
        let safe = max(0, min(index, count - 1))
        if let current = pvc.viewControllers?.first as? PageHost {
            if current.index != safe {
                pvc.setViewControllers([context.coordinator.host(safe)], direction: safe > current.index ? .forward : .reverse, animated: true)
            } else {
                current.rootView = AnyView(page(safe))
            }
        }
    }

    final class PageHost: UIHostingController<AnyView> {
        var index = 0
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageCurlBook

        init(_ parent: PageCurlBook) { self.parent = parent }

        func host(_ i: Int) -> PageHost {
            let h = PageHost(rootView: AnyView(parent.page(i)))
            h.index = i
            h.view.backgroundColor = .clear
            return h
        }

        func pageViewController(_ pvc: UIPageViewController, viewControllerBefore vc: UIViewController) -> UIViewController? {
            guard let h = vc as? PageHost, h.index > 0 else { return nil }
            return host(h.index - 1)
        }

        func pageViewController(_ pvc: UIPageViewController, viewControllerAfter vc: UIViewController) -> UIViewController? {
            guard let h = vc as? PageHost, h.index + 1 < parent.count else { return nil }
            return host(h.index + 1)
        }

        func pageViewController(_ pvc: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            guard completed, let h = pvc.viewControllers?.first as? PageHost else { return }
            parent.index = h.index
            SoundPlayer.shared.play(.whoosh, volume: 0.3)
        }
    }
}

/// The notebook's buttons: chunky like the rest of the app but compact, so a
/// title and four buttons fit in one row and no label ever wraps.
private struct NotebookToolStyle: ButtonStyle {
    var primary = false
    /// A mode that is switched on (Write): light blue, so it reads as "on".
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Theme.font(17, .bold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(Capsule().fill(primary ? Theme.sunshine : selected ? Color(hex: 0xBFE3FF) : Color.white))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 3))
            .background(Capsule().fill(Theme.ink).offset(y: pressed ? 0 : 4))
            .offset(y: pressed ? 4 : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(Capsule())
    }
}

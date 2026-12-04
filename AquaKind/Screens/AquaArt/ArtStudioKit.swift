import PencilKit
import SwiftUI

// The parts every Aqua Art studio shares, so colouring Bubbles or drawing
// your own always looks and works the same: a big sheet of paper, and
// glossy round buttons floating round it.
//
//   ✕ ─────────────────────────────── ✓
//   S │                             │ undo
//   i │         the paper           │ tools
//   z │                             │
//   e └──── ● ● ● ● ● ● ● + ────────┘

// MARK: - Tools

enum ArtTool: String, CaseIterable, Identifiable {
    case fill, brush, crayon, pencil, paint, eraser
    /// Hold a shape you drew to pick it up: drag to move it, pinch to make it
    /// bigger or smaller. It doesn't draw.
    case move
    var id: String { rawValue }

    var title: String {
        switch self {
        case .fill: "Fill"
        case .brush: "Brush"
        case .crayon: "Crayon"
        case .pencil: "Pencil"
        case .paint: "Watercolour"
        case .eraser: "Eraser"
        case .move: "Move and size"
        }
    }

    /// The word under the tool's picture. "Rubber" is what kids in India call an eraser.
    var label: String {
        switch self {
        case .paint: "Paint"
        case .eraser: "Rubber"
        case .move: "Size"
        default: title
        }
    }

    var systemImage: String {
        switch self {
        case .fill: "drop.fill"
        case .brush: "paintbrush.pointed.fill"
        case .crayon: "pencil.tip"
        case .pencil: "pencil"
        case .paint: "paintbrush.fill"
        case .eraser: "eraser.fill"
        case .move: "arrow.up.left.and.arrow.down.right"
        }
    }

    /// Each tool's own colour, so they're easy to tell apart without words.
    var tint: Color {
        switch self {
        case .fill: Color(hex: 0xF5A623)
        case .brush: Theme.coral
        case .crayon: Theme.violet
        case .pencil: Theme.sky
        case .paint: Color(hex: 0x2FB5C2)   // watery teal, not pink like the Brush
        case .eraser: Color(hex: 0x4FA3E0)
        case .move: Color(hex: 0x8E6CF0)
        }
    }

    /// Tools that draw lines (they have a size).
    var hasSize: Bool { self != .fill && self != .move }
    /// Tools that put colour on the page (Move only picks shapes up).
    var draws: Bool { self != .fill && self != .move }

    /// The iPad's own PencilKit brush for this tool.
    func pencilKitTool(color hex: UInt32, size: BrushSize, scale: CGFloat = 1) -> any PKTool {
        let color = UIColor(hex: hex)
        let w = size.width * scale
        switch self {
        case .fill, .brush: return PKInkingTool(.marker, color: color, width: w)
        // Half see-through, like a real wax crayon: a colour laid over any
        // other colour (crayon, brush, fill or the fish's own paint) mixes
        // with it, half and half (red, then yellow on top, makes orange),
        // instead of hiding it. PencilKit's crayon is fully solid otherwise.
        // Going over the same spot again with the same colour makes it richer.
        case .crayon: return PKInkingTool(.crayon, color: color.withAlphaComponent(0.5), width: w)
        // A crisp, thin line like a real pencil (PencilKit's own "pencil" is grainy, like a crayon).
        case .pencil: return PKInkingTool(.monoline, color: color, width: max(2, w * 0.35))
        case .paint: return PKInkingTool(.watercolor, color: color, width: w * 1.4)
        case .eraser: return PKEraserTool(.bitmap, width: w * 1.5)
        // Never draws (the page is switched off for drawing while it's picked):
        // just a steady tool so the canvas doesn't keep swapping it.
        case .move: return PKInkingTool(.marker, color: color, width: w)
        }
    }

    /// For colouring an outline fish: fill parts, or paint on top.
    /// Paint is watercolour: colours laid over each other blend (red, then
    /// orange on top, mixes into a soft red-to-orange), unlike the Brush.
    static let fishColouring: [ArtTool] = [.fill, .brush, .paint, .crayon, .pencil, .eraser]
    /// For drawing your own.
    /// For drawing your own: two brushes, the paint bucket (fills a closed
    /// shape) and the rubber.
    /// Paint (watercolour) is there too, so colours can be blended into each other.
    /// Size (move) lets the child pick up a shape they drew and resize it.
    static let freeDrawing: [ArtTool] = [.brush, .paint, .pencil, .crayon, .fill, .eraser, .move]
}

/// Each tool's own colour and size, kept between visits, and the tool used last.
enum ToolMemory {
    private static let defaults = UserDefaults.standard

    /// A tool's colour: the one picked for it last, else black for lines
    /// and orange for the paint bucket.
    static func color(for tool: ArtTool, else fallback: UInt32? = nil) -> UInt32 {
        if let saved = defaults.object(forKey: "studio.color.\(tool.rawValue)") as? Int { return UInt32(saved) }
        return fallback ?? (tool == .fill ? 0xFF8A4C : 0x1F1F24)
    }

    static func setColor(_ hex: UInt32, for tool: ArtTool) {
        defaults.set(Int(hex), forKey: "studio.color.\(tool.rawValue)")
    }

    static func size(for tool: ArtTool) -> BrushSize {
        let i = defaults.object(forKey: "studio.size.\(tool.rawValue)") as? Int ?? 1
        let all = BrushSize.allCases
        return all[min(all.count - 1, max(0, i))]
    }

    static func setSize(_ size: BrushSize, for tool: ArtTool) {
        defaults.set(BrushSize.allCases.firstIndex(of: size) ?? 1, forKey: "studio.size.\(tool.rawValue)")
    }

    static var lastTool: ArtTool? {
        get { defaults.string(forKey: "studio.lastTool").flatMap(ArtTool.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: "studio.lastTool") }
    }
}

enum BrushSize: CaseIterable, Identifiable {
    case small, medium, large
    var id: Self { self }
    var title: String { self == .small ? "Small" : self == .medium ? "Medium" : "Large" }
    /// Width in the drawing's own units (an outline canvas zooms it up on screen).
    var width: CGFloat { self == .small ? 5 : self == .medium ? 11 : 20 }
    var dot: CGFloat { self == .small ? 10 : self == .medium ? 18 : 26 }
}

enum Palette {
    struct Swatch {
        let name: String
        let hex: UInt32
        /// Light colours get a dark tick when chosen, dark ones a white tick.
        var isLight = false
    }

    /// In rainbow order, so colours are easy to find:
    /// red and warm → greens → blues → purple and pink → brown, grey, black, white.
    static let colors: [Swatch] = [
        Swatch(name: "Red", hex: 0xE84545), Swatch(name: "Orange", hex: 0xFF8A4C),
        Swatch(name: "Peach", hex: 0xFF9E80, isLight: true), Swatch(name: "Yellow", hex: 0xFFC93C, isLight: true),
        Swatch(name: "Lemon", hex: 0xFFE27A, isLight: true), Swatch(name: "Green", hex: 0x5CC46B),
        Swatch(name: "Mint", hex: 0x7FE0C4, isLight: true), Swatch(name: "Aqua", hex: 0x4FC3D9),
        Swatch(name: "Blue", hex: 0x5B8DEF), Swatch(name: "Purple", hex: 0x8E7CF0),
        Swatch(name: "Pink", hex: 0xFF5C8A), Swatch(name: "Brown", hex: 0xA0673A),
        Swatch(name: "Grey", hex: 0x9AA5B1, isLight: true), Swatch(name: "Black", hex: 0x1F1F24),
        Swatch(name: "White", hex: 0xFFFFFF, isLight: true),
    ]

    /// The few colours always on the page (the "+" has every other one).
    static let quick: [Swatch] = ["Black", "White", "Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "Brown"]
        .compactMap { name in Palette.colors.first { $0.name == name } }

    static func swatch(for hex: UInt32) -> Swatch? {
        colors.first { $0.hex == hex }
    }
}

// MARK: - The studio layout

/// The whole screen is a white page. ✕ and ✓ float in the top corners;
/// the tools and the colours are two floating palettes (like the iPad's own
/// Notes): drag one by its handle to any edge, swipe it into the edge to
/// tuck it away (tap the little bubble to bring it back), double-tap a tool
/// for its size. Pinch zooms the page (two fingers move it).
struct StudioScaffold<Canvas: View>: View {
    /// Read aloud (it isn't shown: the page speaks for itself).
    let title: String
    /// Kept for callers; not shown.
    var step: String? = nil
    var onBack: () -> Void

    let tools: [ArtTool]
    @Binding var tool: ArtTool
    @Binding var size: BrushSize
    @Binding var colorHex: UInt32
    var canUndo: Bool
    var canClear: Bool
    var onUndo: () -> Void
    var onClear: () -> Void
    var canRedo = false
    var onRedo: () -> Void = {}
    /// Every tap on a tool, even the one already chosen (the guide listens).
    var onToolTap: (ArtTool) -> Void = { _ in }

    var nextTitle: String
    var nextIcon: String = "checkmark"
    var canGoNext: Bool
    var onNext: () -> Void
    /// Small extra buttons next to ✕ (like "Start from an outline").
    var extras: AnyView? = nil
    /// The page's zoom (shows + − buttons when given).
    var zoom: Binding<CGFloat>? = nil
    /// Opens on the tool used last time (drawing your own).
    var remembersTool = false

    @ViewBuilder var canvas: Canvas

    @State private var confirmClear = false
    // Where each palette floats (its middle, as a share of the screen), remembered.
    // The first time: the tools stand in a column on the left, the colours lie
    // in a row along the bottom (new keys, so everyone starts this way once).
    @AppStorage("studio.v2.toolX") private var toolX = 0.06
    @AppStorage("studio.v2.toolY") private var toolY = 0.56
    @AppStorage("studio.v2.colourX") private var colourX = 0.5
    @AppStorage("studio.v2.colourY") private var colourY = 0.93
    @AppStorage("studio.toolsTucked") private var toolsTucked = false
    @AppStorage(DrawWith.key) private var drawWithRaw = DrawWith.auto.rawValue
    @AppStorage("studio.coloursTucked") private var coloursTucked = false

    private var toolDock: PaletteDock { PaletteDock.facing(x: toolX, y: toolY) }

    var body: some View {
        // Exactly the screen's size: nothing on the page can make it taller
        // and push ✕ and ✓ off the top.
        GeometryReader { geo in
            studio.frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var studio: some View {
        ZStack {
            FloatingPalette(x: $toolX, y: $toolY, tucked: $toolsTucked) { axis in
                toolPalette(axis)
            } tuckedIcon: {
                PenIcon(tool: tool, colorHex: colorHex, selected: false, pointing: .bottom)
                    .frame(width: 34, height: 50)
            }
            FloatingPalette(x: $colourX, y: $colourY, tucked: $coloursTucked) { axis in
                ColourPalette(colorHex: $colorHex, axis: axis)
                    .opacity(tool == .eraser ? 0.45 : 1)
                    .guideTarget("artPalette")
            } tuckedIcon: {
                Circle().fill(Color(hex: colorHex))
                    .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 1.5))
                    .frame(width: 36, height: 36)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The page fills the whole screen (even behind the status bar), but as a
        // background: it can't stretch this layer, so ✕ and ✓ stay on screen.
        .background {
            ZStack {
                Color.white
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .guideTarget("artFish")
                    .accessibilityLabel(title)
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .topLeading) {
            VStack(spacing: 12) {
                GlossyCircleButton(symbol: "xmark", tint: Color(hex: 0xF0506E), size: 50, label: "Close", action: onBack)
                if let extras { extras }
            }
            .padding(.leading, 18)
            .padding(.top, 12)
        }
        .overlay(alignment: .topTrailing) {
            GlossyCircleButton(symbol: nextIcon, tint: Color(hex: 0x4CC15A), size: 70, label: nextTitle, action: onNext)
                .disabled(!canGoNext)
                .opacity(canGoNext ? 1 : 0.45)
                .guideTarget("artNext")
                .padding(.trailing, 14)
                .padding(.top, 10)
        }
        .overlay(alignment: .bottomTrailing) {
            if let zoom, zoom.wrappedValue > 1.01 {
                ZoomChip(zoom: zoom).padding(.trailing, 16).padding(.bottom, colourY > 0.8 ? 96 : 16)
            }
        }
        .animation(.spring(duration: 0.3), value: zoom?.wrappedValue ?? 1 > 1.01)
        .foregroundStyle(Theme.ink)
        // Every tool keeps its own colour and size; changing one never changes the others.
        .onAppear {
            if remembersTool, let last = ToolMemory.lastTool, tools.contains(last) { tool = last }
            colorHex = ToolMemory.color(for: tool, else: colorHex)
            size = ToolMemory.size(for: tool)
        }
        .onChange(of: tool) { _, t in
            colorHex = ToolMemory.color(for: t)
            size = ToolMemory.size(for: t)
            // Not Size: the page should open ready to draw, not to move things.
            if remembersTool, t != .move { ToolMemory.lastTool = t }
        }
        .onChange(of: colorHex) { _, c in ToolMemory.setColor(c, for: tool) }
        .onChange(of: size) { _, s in ToolMemory.setSize(s, for: tool) }
        .alert("Start again?", isPresented: $confirmClear) {
            Button("Start again", role: .destructive, action: onClear)
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Everything on the page gets washed away. You can still tap Undo after.")
        }
    }

    @ViewBuilder
    private func toolPalette(_ axis: Axis) -> some View {
        let stack = axis == .vertical ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
        stack {
            smallButton("arrow.uturn.backward", "Undo", enabled: canUndo, action: onUndo)
            smallButton("arrow.uturn.forward", "Redo", enabled: canRedo, action: onRedo)
            Divider().frame(width: axis == .vertical ? 36 : nil, height: axis == .vertical ? nil : 36)
            ForEach(tools) { t in
                // Each pen shows its own colour.
                ToolPen(tool: t, selected: tool == t, colorHex: tool == t ? colorHex : ToolMemory.color(for: t),
                        size: $size, pointing: toolDock) {
                    withAnimation(.spring(duration: 0.3)) { tool = t }
                    onToolTap(t)
                }
                .guideTarget(ArtCoach.toolTarget(t))
            }
            Divider().frame(width: axis == .vertical ? 36 : nil, height: axis == .vertical ? nil : 36)
            drawWithSwitch
            smallButton("trash", "Start again", enabled: canClear) { confirmClear = true }
        }
    }

    /// Draw with a finger, or only with the Apple Pencil (palm can rest on the page).
    private var drawWithSwitch: some View {
        let pencil = DrawWith(rawValue: drawWithRaw)?.pencilOnly == true
        return VStack(spacing: 1) {
            Image(systemName: pencil ? "applepencil" : "hand.point.up.left.fill")
                .font(.system(size: 19, weight: .bold))
                .contentTransition(.symbolEffect(.replace))
            Text(pencil ? "Pencil" : "Finger")
                .font(Theme.font(10, .heavy))
        }
        .foregroundStyle(pencil ? .white : Theme.ink)
        .frame(width: 50, height: 46)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(pencil ? Color(hex: 0x5B8DEF) : Color(hex: 0xFFE27A)))
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(duration: 0.3)) {
                drawWithRaw = (pencil ? DrawWith.finger : DrawWith.pencil).rawValue
            }
        }
        .accessibilityElement()
        .accessibilityLabel(pencil ? "Drawing with the Pencil only. Tap to draw with your finger."
                                   : "Drawing with your finger. Tap to draw with the Pencil only.")
        .accessibilityAddTraits(.isButton)
    }

    private func smallButton(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Color(hex: 0xF1F4F8)))
        }
        .buttonStyle(SquishStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }
}

// MARK: - Floating palettes

/// Which way a palette faces (the tools' tips point away from it).
enum PaletteDock: String {
    case left, right, top, bottom
    var axis: Axis { self == .left || self == .right ? .vertical : .horizontal }

    /// Near a side: a column facing in. Anywhere else: a row, facing up or down.
    static func facing(x: Double, y: Double) -> PaletteDock {
        if x < 0.16 { return .left }
        if x > 0.84 { return .right }
        return y < 0.5 ? .top : .bottom
    }
}

/// A frosted pill that floats anywhere on the page. Drag it slowly to put it
/// where you like (near a side it stands up as a column, elsewhere it lies
/// as a row). Swipe it quickly and it shrinks into a round button; tap the
/// button to open it again.
struct FloatingPalette<Content: View, Tucked: View>: View {
    /// Its middle, as a share of the screen (0…1).
    @Binding var x: Double
    @Binding var y: Double
    @Binding var tucked: Bool
    @ViewBuilder var content: (Axis) -> Content
    @ViewBuilder var tuckedIcon: () -> Tucked

    @State private var drag: CGSize = .zero
    @State private var carrying = false
    @State private var paletteSize = CGSize(width: 300, height: 70)

    private var dock: PaletteDock { PaletteDock.facing(x: x, y: y) }

    var body: some View {
        GeometryReader { geo in
            Group {
                if tucked {
                    Button {
                        withAnimation(.spring(duration: 0.35)) { tucked = false }
                    } label: {
                        tuckedIcon()
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Color(hex: 0xFBFCFE).opacity(0.96)))
                            .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 1))
                            .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
                    }
                    .buttonStyle(SquishStyle())
                    .accessibilityLabel("Show the palette")
                } else {
                    palette
                        // While it's carried, it's one flat picture that just slides
                        // (nothing inside is redrawn on every frame).
                        .modifier(FlattenWhile(on: carrying))
                        .onGeometryChange(for: CGSize.self) { $0.size } action: { paletteSize = $0 }
                }
            }
            .position(clamped(in: geo.size))
            .offset(drag)
            .transaction { if drag != .zero { $0.animation = nil } }
            .animation(.spring(duration: 0.35), value: tucked)
            .animation(.spring(duration: 0.4), value: dock)
            .gesture(moveGesture(in: geo.size))
        }
    }

    private var palette: some View {
        let axis = dock.axis
        let layout = axis == .vertical ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            // The handle: a little bar to grab.
            Capsule().fill(.black.opacity(0.22))
                .frame(width: axis == .vertical ? 34 : 6, height: axis == .vertical ? 6 : 34)
                .padding(8)
                .contentShape(Rectangle())
                .accessibilityLabel("Move the palette")
            content(axis)
        }
        .padding(axis == .vertical ? EdgeInsets(top: 6, leading: 8, bottom: 12, trailing: 8)
                                   : EdgeInsets(top: 8, leading: 6, bottom: 8, trailing: 12))
        // Solid (a live blur over the page re-renders under every stroke: laggy).
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Color(hex: 0xFBFCFE).opacity(0.96)))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.black.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
    }

    /// Where it sits, kept fully on screen.
    private func clamped(in screen: CGSize) -> CGPoint {
        let size = tucked ? CGSize(width: 60, height: 60) : paletteSize
        let halfW = min(screen.width / 2, size.width / 2 + 8), halfH = min(screen.height / 2, size.height / 2 + 8)
        return CGPoint(x: min(screen.width - halfW, max(halfW, x * screen.width)),
                       y: min(screen.height - halfH, max(halfH, y * screen.height)))
    }

    /// Drag slowly to move it; flick it to tuck it away.
    private func moveGesture(in screen: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .global)
            .onChanged { value in
                if !carrying { carrying = true }
                drag = value.translation
            }
            .onEnded { value in
                carrying = false
                let t = value.translation
                let fling = hypot(value.predictedEndTranslation.width - t.width,
                                  value.predictedEndTranslation.height - t.height)
                if fling > 160 && !tucked {
                    withAnimation(.spring(duration: 0.35)) { drag = .zero; tucked = true }
                    return
                }
                // Put it down where it was let go.
                let start = clamped(in: screen)
                let end = CGPoint(x: start.x + t.width, y: start.y + t.height)
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) {
                    x = Double(min(1, max(0, end.x / max(1, screen.width))))
                    y = Double(min(1, max(0, end.y / max(1, screen.height))))
                    drag = .zero
                }
            }
    }
}

/// A tool drawn like the real thing (a brush, a pencil, a crayon, the
/// bucket, a rubber). The chosen one pops out. Double-tap it for its size.
struct ToolPen: View {
    let tool: ArtTool
    let selected: Bool
    let colorHex: UInt32
    @Binding var size: BrushSize
    /// The palette's edge: the tip points away from it, at the page.
    var pointing: PaletteDock
    var action: () -> Void

    @State private var showSize = false

    var body: some View {
        let lying = pointing.axis == .horizontal
        PenIcon(tool: tool, colorHex: colorHex, selected: selected, pointing: pointing)
            .frame(width: lying ? 44 : 86, height: lying ? 86 : 44)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                action()
                if tool.hasSize { showSize = true }
            }
            .onTapGesture(perform: action)
            .popover(isPresented: $showSize) {
                SizePicker(size: $size, colorHex: tool == .eraser ? 0xC9D2DC : colorHex)
                    .presentationCompactAdaptation(.popover)
            }
            .accessibilityElement()
            .accessibilityLabel(tool.title)
            .accessibilityHint(tool.hasSize ? "Double-tap twice to change its size" : "")
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// The size popover: three dots, small to big.
struct SizePicker: View {
    @Binding var size: BrushSize
    var colorHex: UInt32

    var body: some View {
        HStack(spacing: 18) {
            ForEach(BrushSize.allCases) { s in
                Button { size = s } label: {
                    Circle().fill(Color(hex: colorHex))
                        .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: 1))
                        .frame(width: s.dot + 6, height: s.dot + 6)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(size == s ? Theme.sunshine.opacity(0.5) : Color(hex: 0xF1F4F8)))
                        .overlay(Circle().strokeBorder(size == s ? Theme.ink : .clear, lineWidth: 2.5))
                }
                .buttonStyle(SquishStyle())
                .accessibilityLabel("\(s.title) size")
            }
        }
        .padding(16)
    }
}

/// Each tool drawn like the iPad's own pens, but chunkier and brighter for
/// small hands: a long white body with a coloured band, and its own tip
/// dipped in the colour you picked. The tip always points at the page; the
/// chosen tool slides forward towards it.
struct PenIcon: View {
    let tool: ArtTool
    let colorHex: UInt32
    var selected: Bool
    /// The edge the palette sits on (the tip points away from it).
    var pointing: PaletteDock

    var body: some View {
        GeometryReader { geo in
            let lying = pointing.axis == .horizontal
            // Drawn tip-up, w × h, then turned.
            let w = (lying ? geo.size.width : geo.size.height) * 0.78
            let h = (lying ? geo.size.height : geo.size.width) * 1.0
            pen(w: w, h: h)
                .frame(width: w, height: h)
                // Chosen: forward, towards the page.
                .offset(y: selected ? -h * 0.06 : h * 0.14)
                .rotationEffect(.degrees(turn))
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .animation(.spring(duration: 0.3), value: selected)
    }

    /// Tip-up drawing → tip towards the page.
    private var turn: Double {
        switch pointing {
        case .bottom: 0      // palette at the bottom: tips up
        case .top: 180       // at the top: tips down
        case .left: 90       // on the left: tips right
        case .right: -90     // on the right: tips left
        }
    }

    private var ink: Color { Color(hex: colorHex) }
    private let edge = Color(hex: 0x1F2A44).opacity(0.35)

    /// Round-looking shading across a barrel: light on the left, a shine, darker on the right.
    private func barrel(_ c: Color) -> LinearGradient {
        LinearGradient(stops: [
            .init(color: c.mix(with: .black, by: 0.06), location: 0),
            .init(color: c.mix(with: .white, by: 0.55), location: 0.28),
            .init(color: c, location: 0.55),
            .init(color: c.mix(with: .black, by: 0.2), location: 1),
        ], startPoint: .leading, endPoint: .trailing)
    }

    private let pearl = Color(hex: 0xF7F8FB)

    @ViewBuilder
    private func pen(w: CGFloat, h: CGFloat) -> some View {
        Group {
            switch tool {
            case .brush: brush(w: w, h: h)
            // Its own look (it used to share the Brush's, so the two looked the same).
            case .paint: watercolour(w: w, h: h)
            case .pencil: pencil(w: w, h: h)
            case .crayon: crayon(w: w, h: h)
            case .fill: bucket(w: w, h: h)
            case .eraser: eraser(w: w, h: h)
            case .move: mover(w: w, h: h)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 2, x: 1, y: 2)
        // Drawn once on the GPU: gradients and shadows don't slow down dragging.
        .drawingGroup()
    }

    /// A white pearly barrel with rounded ends and a coloured ring.
    private func pearlBody(w: CGFloat, h: CGFloat, ring: Color) -> some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: w * 0.12, bottomLeadingRadius: w * 0.4,
                                           bottomTrailingRadius: w * 0.4, topTrailingRadius: w * 0.12)
        return shape.fill(barrel(pearl))
            .overlay(alignment: .top) {
                Rectangle().fill(barrel(ring)).frame(height: h * 0.1).padding(.top, h * 0.08)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(edge, lineWidth: 1))
            .frame(width: w, height: h)
    }

    private func brush(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            // A plump tuft of bristles, dipped in the colour (with a wet shine).
            Teardrop().fill(barrel(ink))
                .overlay(Teardrop().stroke(edge, lineWidth: 1))
                .overlay(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.55)).frame(width: w * 0.08, height: h * 0.1)
                        .offset(x: w * 0.14, y: h * 0.02)
                }
                .frame(width: w * 0.6, height: h * 0.26)
            // Shiny metal collar.
            RoundedRectangle(cornerRadius: 2).fill(barrel(Color(hex: 0xC3CCD6)))
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.66, height: h * 0.12)
            pearlBody(w: w * 0.62, h: h * 0.62, ring: Theme.coral)
        }
    }

    /// Move and size: a dotted box with arrows out of its corners (like the
    /// handles you pull to make a picture bigger).
    private func mover(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: w * 0.14).fill(barrel(pearl))
                .overlay(RoundedRectangle(cornerRadius: w * 0.14).strokeBorder(edge, lineWidth: 1))
            RoundedRectangle(cornerRadius: w * 0.08)
                .strokeBorder(Color(hex: 0x8E6CF0), style: StrokeStyle(lineWidth: max(1.5, w * 0.05), dash: [w * 0.1, w * 0.07]))
                .padding(w * 0.16)
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: w * 0.34, weight: .heavy))
                .foregroundStyle(Color(hex: 0x8E6CF0))
        }
        .frame(width: w * 0.86, height: w * 0.86)
        .frame(width: w, height: h, alignment: .top)
    }

    /// Paint (watercolour): a wide, flat brush, dripping wet, on a long wooden
    /// handle. Clearly not the round, pearly Brush next to it.
    private func watercolour(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            // A broad, flat tip, soaked in the colour, with a drop about to fall.
            ZStack(alignment: .bottom) {
                UnevenRoundedRectangle(topLeadingRadius: w * 0.08, bottomLeadingRadius: w * 0.04,
                                       bottomTrailingRadius: w * 0.04, topTrailingRadius: w * 0.08)
                    .fill(barrel(ink.opacity(0.85)))
                    .overlay(UnevenRoundedRectangle(topLeadingRadius: w * 0.08, bottomLeadingRadius: w * 0.04,
                                                    bottomTrailingRadius: w * 0.04, topTrailingRadius: w * 0.08)
                        .strokeBorder(edge, lineWidth: 1))
                    // Soft watery streaks in the bristles.
                    .overlay(HStack(spacing: w * 0.1) {
                        ForEach(0..<3, id: \.self) { _ in Capsule().fill(.white.opacity(0.35)).frame(width: max(1.5, w * 0.04)) }
                    }.padding(.vertical, h * 0.03))
            }
            .frame(width: w * 0.78, height: h * 0.2)
            .overlay(alignment: .top) {
                Image(systemName: "drop.fill")
                    .font(.system(size: w * 0.22, weight: .bold))
                    .foregroundStyle(ink.opacity(0.8))
                    .offset(x: w * 0.3, y: -h * 0.08)
            }
            // A wide silver band.
            RoundedRectangle(cornerRadius: 2).fill(barrel(Color(hex: 0xC3CCD6)))
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.8, height: h * 0.14)
            // A long wooden handle, getting thinner towards the end.
            Trapezoid(inset: 0.22, upsideDown: true).fill(barrel(Color(hex: 0xC98B4F)))
                .overlay(Trapezoid(inset: 0.22, upsideDown: true).stroke(edge, lineWidth: 1))
                .frame(width: w * 0.42, height: h * 0.58)
        }
    }

    private func pencil(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            // Sharpened wood, the lead in the colour.
            ZStack(alignment: .top) {
                Triangle().fill(barrel(Color(hex: 0xF6D7A7)))
                Triangle().fill(ink).frame(width: w * 0.24, height: h * 0.07)
            }
            .overlay(Triangle().stroke(edge, lineWidth: 1))
            .frame(width: w * 0.72, height: h * 0.22)
            // A yellow school pencil…
            Rectangle().fill(barrel(Color(hex: 0xFFC93C)))
                .overlay(HStack(spacing: w * 0.18) {
                    ForEach(0..<2, id: \.self) { _ in Rectangle().fill(.black.opacity(0.06)).frame(width: 1) }
                })
                .overlay(Rectangle().strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.72, height: h * 0.54)
            // …a silver band and a pink rubber.
            Rectangle().fill(barrel(Color(hex: 0xC3CCD6)))
                .overlay(Rectangle().strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.72, height: h * 0.07)
            UnevenRoundedRectangle(bottomLeadingRadius: w * 0.25, bottomTrailingRadius: w * 0.25)
                .fill(barrel(Color(hex: 0xFF9EB1)))
                .overlay(UnevenRoundedRectangle(bottomLeadingRadius: w * 0.25, bottomTrailingRadius: w * 0.25).strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.72, height: h * 0.11)
        }
    }

    private func crayon(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            // A rounded wax point.
            UnevenRoundedRectangle(topLeadingRadius: w * 0.3, topTrailingRadius: w * 0.3)
                .fill(barrel(ink))
                .overlay(UnevenRoundedRectangle(topLeadingRadius: w * 0.3, topTrailingRadius: w * 0.3).strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.5, height: h * 0.14)
            Trapezoid(inset: 0.18).fill(barrel(ink)).overlay(Trapezoid(inset: 0.18).stroke(edge, lineWidth: 1))
                .frame(width: w * 0.8, height: h * 0.08)
            // The fat crayon, its paper wrapper with wavy stripes.
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.16).fill(barrel(ink))
                Rectangle().fill(barrel(.white))
                    .frame(height: h * 0.36)
                    .overlay(VStack(spacing: h * 0.05) {
                        ForEach(0..<3, id: \.self) { _ in
                            Capsule().fill(ink.opacity(0.85)).frame(height: max(2, h * 0.025))
                        }
                    }.padding(.horizontal, w * 0.12))
            }
            .clipShape(RoundedRectangle(cornerRadius: w * 0.16))
            .overlay(RoundedRectangle(cornerRadius: w * 0.16).strokeBorder(edge, lineWidth: 1))
            .frame(width: w * 0.8, height: h * 0.74)
        }
    }

    /// Fill: a paint pail, the picture kids know from every drawing app. The
    /// paint inside (and the drip running down) is the colour you picked; a
    /// big drop is about to land on the page.
    private func bucket(w: CGFloat, h: CGFloat) -> some View {
        let pail = Trapezoid(inset: 0.12, upsideDown: true)
        return VStack(spacing: h * 0.02) {
            // The drop, falling towards the page.
            Image(systemName: "drop.fill")
                .font(.system(size: w * 0.46, weight: .bold))
                .foregroundStyle(barrel(ink))
                .overlay(Image(systemName: "drop").font(.system(size: w * 0.46, weight: .regular)).foregroundStyle(edge))
                .frame(height: h * 0.2)
            ZStack(alignment: .top) {
                // The pail: shiny metal, a coloured label band, paint to the brim.
                pail.fill(barrel(Color(hex: 0xD5DCE6)))
                    .overlay(alignment: .center) {
                        Rectangle().fill(barrel(Color(hex: 0xF5A623)))
                            .frame(height: h * 0.07)
                            .offset(y: h * 0.04)
                    }
                    .clipShape(pail)
                    .overlay(pail.stroke(edge, lineWidth: 1))
                // Paint to the brim, with a drip running down the side.
                Ellipse().fill(barrel(ink))
                    .overlay(Ellipse().stroke(edge, lineWidth: 1))
                    .frame(width: w * 1.0, height: h * 0.08)
                    .offset(y: -h * 0.03)
                Capsule().fill(ink)
                    .frame(width: w * 0.14, height: h * 0.14)
                    .offset(x: w * 0.3, y: h * 0.02)
            }
            .frame(width: w * 1.0, height: h * 0.36)
            // The wire handle, hanging below.
            Circle()
                .trim(from: 0, to: 0.5)
                .stroke(Color(hex: 0x8A97A8), style: StrokeStyle(lineWidth: max(2, w * 0.07), lineCap: .round))
                .frame(width: w * 0.8, height: w * 0.8)
                .frame(height: h * 0.2, alignment: .top)
                .offset(y: -h * 0.1)
            Spacer(minLength: 0)
        }
        .frame(width: w, height: h, alignment: .top)
    }

    private func eraser(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            // A soft pink rubber end, like the iPad's eraser.
            UnevenRoundedRectangle(topLeadingRadius: w * 0.32, topTrailingRadius: w * 0.32)
                .fill(barrel(Color(hex: 0xFF9EB1)))
                .overlay(UnevenRoundedRectangle(topLeadingRadius: w * 0.32, topTrailingRadius: w * 0.32).strokeBorder(edge, lineWidth: 1))
                .frame(width: w * 0.72, height: h * 0.26)
            pearlBody(w: w * 0.72, h: h * 0.74, ring: Color(hex: 0x5B8DEF))
        }
    }
}

/// A paintbrush tuft: round at the bottom, a soft point at the top.
nonisolated private struct Teardrop: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.maxY), control1: CGPoint(x: r.midX + r.width * 0.15, y: r.minY + r.height * 0.3),
                   control2: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: r.minX, y: r.midY),
                   control2: CGPoint(x: r.midX - r.width * 0.15, y: r.minY + r.height * 0.3))
        p.closeSubpath()
        return p
    }
}

nonisolated private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

nonisolated private struct Trapezoid: Shape {
    var inset: CGFloat = 0.25
    var upsideDown = false
    func path(in r: CGRect) -> Path {
        var p = Path()
        let i = r.width * inset
        if upsideDown {
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - i, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + i, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.minX + i, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX - i, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
        p.closeSubpath()
        return p
    }
}

/// The colours, in a floating palette (a column or a row).
struct ColourPalette: View {
    @Binding var colorHex: UInt32
    var axis: Axis
    /// In a theme aquarium the pill holds the theme's own colours.
    @Environment(GameState.self) private var game: GameState?

    var body: some View {
        let layout = axis == .vertical ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        let swatches = game?.activeTheme?.swatches ?? Palette.quick
        layout {
            ForEach(swatches, id: \.hex) { swatch in
                ColourSwatch(swatch: swatch, isSelected: colorHex == swatch.hex) {
                    withAnimation(.spring(duration: 0.25)) { colorHex = swatch.hex }
                }
            }
            MoreColours(colorHex: $colorHex)
        }
    }
}

/// + and − for the page's zoom, small, in the corner.
struct ZoomChip: View {
    @Binding var zoom: CGFloat

    var body: some View {
        HStack(spacing: 4) {
            button("minus.magnifyingglass", "Zoom out", enabled: zoom > 1.01) { zoom = max(1, zoom / 1.5) < 1.05 ? 1 : zoom / 1.5 }
            button("plus.magnifyingglass", "Zoom in", enabled: zoom < 3.99) { zoom = min(4, zoom * 1.5) }
        }
        .padding(5)
        .background(Capsule().fill(Color(hex: 0xFBFCFE).opacity(0.96)))
        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
    }

    private func button(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(duration: 0.35)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 42, height: 42)
        }
        .buttonStyle(SquishStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }
}

struct StudioTopBar: View {
    let title: String
    var step: String? = nil
    var onBack: () -> Void
    @Environment(GameState.self) private var game

    var body: some View {
        HStack(spacing: 14) {
            BackCircleButton(label: "Back", action: onBack)
            Text(title).font(Theme.font(32))
            if let step {
                Text(step)
                    .font(Theme.font(16, .bold))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Capsule().fill(Theme.cream))
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.3), lineWidth: 2))
            }
            Spacer()
            StatusPill(value: game.data.stars, label: "stars") { StarIcon() }
        }
    }
}

/// The round ← button every Aqua Art screen starts with.
struct BackCircleButton: View {
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.left")
                .font(.system(size: 22, weight: .heavy))
                .frame(width: 56, height: 56)
                .background(Circle().fill(Theme.cream))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.outline))
                .background(Circle().fill(Theme.ink).offset(y: 5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// One colour. The chosen one gets a tick and grows a little.
struct ColourSwatch: View {
    let swatch: Palette.Swatch
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        // A plain tap, not a Button: a Button fights the palette's drag for the
        // touch, which made the colour palette stutter when it was moved.
        Circle()
            .fill(Color(hex: swatch.hex))
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(swatch.isLight ? Theme.ink : .white)
                }
            }
            // A thin ring so white shows on the white pill.
            .overlay(Circle().strokeBorder(.black.opacity(0.12), lineWidth: 1.5))
            .frame(width: 44, height: 44)
            .scaleEffect(isSelected ? 1.15 : 1)
            .contentShape(Circle())
            .onTapGesture(perform: action)
            .accessibilityElement()
            .accessibilityLabel(swatch.name)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { action() }
    }
}

/// The last swatch: a rainbow "+". Tap it for every colour, and the iPad's
/// own colour picker for any colour at all. (Drawn in SwiftUI, so the
/// palette stays light enough to drag smoothly.)
struct MoreColours: View {
    @Binding var colorHex: UInt32
    @State private var open = false

    var body: some View {
        let custom = Palette.swatch(for: colorHex) == nil
        ZStack {
            Circle().fill(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .pink, .red],
                                          center: .center))
            Circle().fill(Color(hex: colorHex)).frame(width: 22, height: 22)
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
        }
        .frame(width: 44, height: 44)
        .overlay(Circle().strokeBorder(custom ? Theme.sunshine : .clear, lineWidth: 3.5))
        .contentShape(Circle())
        .onTapGesture { open = true }
        .accessibilityElement()
        .accessibilityLabel("More colours")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open = true }
        .popover(isPresented: $open) {
            VStack(spacing: 14) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(48), spacing: 10), count: 5), spacing: 10) {
                    ForEach(Palette.colors, id: \.hex) { swatch in
                        ColourSwatch(swatch: swatch, isSelected: colorHex == swatch.hex) {
                            colorHex = swatch.hex
                            open = false
                        }
                    }
                }
                ColorPicker("Any colour", selection: Binding(
                    get: { Color(hex: colorHex) },
                    set: { colorHex = $0.hex }
                ), supportsOpacity: false)
                .font(Theme.font(17, .bold))
                .foregroundStyle(Theme.ink)
            }
            .padding(18)
            .frame(width: 320)
            .presentationCompactAdaptation(.popover)
        }
    }
}

extension Color {
    /// The colour as 0xRRGGBB, the way paint is saved.
    var hex: UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }
        return byte(r) << 16 | byte(g) << 8 | byte(b)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - Zoom and 3D, on the page

/// Little buttons in the corner of the page: zoom in and out, move the
/// zoomed page around (optional).
struct CanvasControls: View {
    @Binding var zoom: CGFloat
    var maxZoom: CGFloat = 3
    /// nil hides the Move button (the page moves with two fingers instead).
    var moving: Binding<Bool>? = nil

    var body: some View {
        VStack(spacing: 8) {
            control("plus.magnifyingglass", "Zoom in", enabled: zoom < maxZoom - 0.01) {
                zoom = min(maxZoom, (zoom * 1.5).rounded(toPlaces: 2))
            }
            control("minus.magnifyingglass", "Zoom out", enabled: zoom > 1.01) {
                let next = zoom / 1.5
                zoom = next < 1.05 ? 1 : next
                if zoom == 1 { moving?.wrappedValue = false }
            }
            if let moving, zoom > 1.01 {
                control(moving.wrappedValue ? "hand.raised.fill" : "hand.raised", "Move the page",
                        enabled: true, selected: moving.wrappedValue) {
                    moving.wrappedValue.toggle()
                }
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: zoom)
    }

    private func control(_ symbol: String, _ label: String, enabled: Bool, selected: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(duration: 0.35)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(selected ? .white : Theme.ink)
                .frame(width: 48, height: 48)
                .background(Circle().fill(selected ? Theme.ink : Theme.cream))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }
}

private extension CGFloat {
    func rounded(toPlaces places: Int) -> CGFloat {
        let m = pow(10, CGFloat(places))
        return (self * m).rounded() / m
    }
}

/// Flattens a view into one picture (only while `on`), so moving it is cheap.
private struct FlattenWhile: ViewModifier {
    var on: Bool
    func body(content: Content) -> some View {
        if on { content.drawingGroup(opaque: false) } else { content }
    }
}

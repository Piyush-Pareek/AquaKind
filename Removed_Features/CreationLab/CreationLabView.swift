import PencilKit
import SwiftUI

/// Test bench for the new AquaArt (Dev Panel → Creation Lab): draw any sea
/// creature, tap "Bring to Life!", tap its nose, and it swims in the tank,
/// in 2D, looking exactly like the drawing.
/// This is for the team to try real kids' drawings, not the final kid UI.
struct CreationLabView: View {
    @Environment(\.dismiss) private var dismiss

    private enum Brush: String, CaseIterable, Identifiable {
        case shape, detail, crayon, eraser
        var id: String { rawValue }
        var title: String {
            switch self {
            case .shape: "Shape"
            case .detail: "Decorate"
            case .crayon: "Crayon"
            case .eraser: "Eraser"
            }
        }
        var symbol: String {
            switch self {
            case .shape: "scribble.variable"
            case .detail: "pencil.tip"
            case .crayon: "pencil.and.scribble"
            case .eraser: "eraser.fill"
            }
        }
    }

    private enum Phase: Equatable { case drawing, tapNose, building }

    @State private var drawing = PKDrawing()
    @State private var undoStack: [PKDrawing] = []
    @State private var redoStack: [PKDrawing] = []
    @State private var brush = Brush.shape
    @State private var colorHex: UInt32 = 0xFF8A4C
    @State private var phase = Phase.drawing
    @State private var info: String?
    @State private var cutout: CreatureCutout?

    private var tool: any PKTool {
        let color = UIColor(Color(hex: colorHex))
        switch brush {
        case .shape: return PKInkingTool(.pen, color: color, width: 26)
        case .detail: return PKInkingTool(.pen, color: color, width: 5)
        case .crayon: return PKInkingTool(.crayon, color: color, width: 16)
        case .eraser: return PKEraserTool(.vector)
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            topBar
            canvasPanel
        }
        .padding(20)
        .background(Color(hex: 0x1E2A38).ignoresSafeArea())
        .statusBarHidden()
        .fullScreenCover(isPresented: Binding(get: { cutout != nil }, set: { if !$0 { cutout = nil } })) {
            if let cutout {
                CreatureTankView(cutout: cutout) { self.cutout = nil }
            }
        }
    }

    // MARK: Top

    private var topBar: some View {
        HStack(spacing: 12) {
            Button("Close") { dismiss() }.buttonStyle(.chunkySecondary)
            Text("🧪 Creation Lab: draw a sea creature").font(Theme.font(24)).foregroundStyle(.white)
            Spacer()
            if let info {
                Text(info).font(Theme.font(15, .bold)).foregroundStyle(Theme.sunshine)
            }
            if phase == .building {
                ProgressView().tint(.white)
            }
            Button(phase == .tapNose ? "Cancel" : "✨ Bring to Life!") {
                info = nil
                phase = phase == .tapNose ? .drawing : .tapNose
            }
            .buttonStyle(.chunky)
            .disabled(drawing.strokes.isEmpty || phase == .building)
        }
    }

    // MARK: Canvas

    private var canvasPanel: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(.white)
                PaintCanvas(drawing: $drawing, tool: tool) { before in
                    undoStack.append(before)
                    redoStack.removeAll()
                }
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .allowsHitTesting(phase == .drawing)

                if phase == .tapNose {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { point in
                            Task { await build(nose: point) }
                        }
                    VStack {
                        Text("👃 Tap where the nose is!")
                            .font(Theme.font(22))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(Capsule().fill(Theme.sunshine))
                        Spacer()
                    }
                    .padding(14)
                    .allowsHitTesting(false)
                }
            }
            toolBar
        }
    }

    private var toolBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(Brush.allCases) { b in
                    Button { brush = b } label: {
                        Label(b.title, systemImage: b.symbol)
                            .font(Theme.font(15, .bold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(brush == b ? Theme.sunshine : Theme.cream))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                iconButton("arrow.uturn.backward", "Undo", enabled: !undoStack.isEmpty) { undo() }
                iconButton("arrow.uturn.forward", "Redo", enabled: !redoStack.isEmpty) { redo() }
                iconButton("trash", "Clear", enabled: !drawing.strokes.isEmpty) {
                    undoStack.append(drawing)
                    redoStack.removeAll()
                    drawing = PKDrawing()
                }
            }
            HStack(spacing: 8) {
                ForEach(Palette.colors, id: \.hex) { swatch in
                    Button { colorHex = swatch.hex } label: {
                        Circle()
                            .fill(Color(hex: swatch.hex))
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(colorHex == swatch.hex ? Theme.sunshine : .white.opacity(0.4),
                                                           lineWidth: colorHex == swatch.hex ? 4 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(swatch.name)
                }
            }
        }
    }

    private func iconButton(_ symbol: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 48, height: 44)
                .background(Capsule().fill(Theme.cream))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(label)
    }

    // MARK: Actions

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(drawing)
        drawing = previous
    }

    private func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(drawing)
        drawing = next
    }

    private func build(nose: CGPoint) async {
        guard let snapshot = CreationCapture.snapshot(of: drawing) else {
            phase = .drawing
            info = "Draw a bigger shape first."
            return
        }
        phase = .building
        let nosePixel = snapshot.pixel(for: nose)
        let started = Date()
        let made = await Task.detached(priority: .userInitiated) {
            CreatureCutout.make(from: snapshot, nose: nosePixel)
        }.value
        phase = .drawing
        guard let made else {
            info = "Couldn't find a shape. Try a thicker outline."
            return
        }
        info = "Ready in \(Int(Date().timeIntervalSince(started) * 1000)) ms"
        cutout = made
    }
}

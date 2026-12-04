import PencilKit
import SwiftUI

/// A transparent PencilKit canvas for SwiftUI.
/// Apple Pencil gets pressure and tilt for free; fingers draw too, because
/// most kids won't have a Pencil.
struct PaintCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var tool: any PKTool
    /// Screen points per drawing unit. The drawing itself stays in the fish's
    /// 270 × 230 box, so it can be saved and reused at any size (and as the
    /// 3D texture); PencilKit renders it sharp at this zoom.
    var zoom: CGFloat = 1
    /// Lets the child pinch to zoom the page (two fingers move it), and
    /// reports the zoom here. nil keeps the fixed `zoom` above.
    var pinchZoom: Binding<CGFloat>? = nil
    /// false: fingers don't draw (the page can still be zoomed and moved).
    var drawingEnabled = true
    /// Finger or Pencil (the tool palette's switch); re-read when it changes.
    @AppStorage(DrawWith.key) private var drawWithRaw = DrawWith.auto.rawValue
    /// A tap on the page, in drawing coordinates (for the paint bucket).
    var onTap: ((CGPoint) -> Void)? = nil
    /// The zoom and the scroll position, whenever they change (so layers
    /// under the drawing, like fills, can move with it).
    var onViewport: ((CGFloat, CGPoint) -> Void)? = nil
    /// Where the finger or Pencil is while drawing (canvas points), nil when lifted.
    var onTouch: (CGPoint?) -> Void = { _ in }
    /// Called after each stroke with the drawing from *before* it, for Undo.
    var onStroke: (PKDrawing) -> Void
    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = FittedCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // Fingers draw (most kids have no Pencil). Once an Apple Pencil touches
        // the page, only the Pencil draws from then on: a resting palm or wrist
        // can't make marks, and fingers zoom and move the page instead.
        canvas.drawingPolicy = DrawWith.current.pencilOnly ? .pencilOnly : .anyInput
        let spotter = PencilSpotter { [weak canvas] in canvas?.drawingPolicy = .pencilOnly }
        canvas.addGestureRecognizer(spotter)
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        // Keep colours exactly as picked; PencilKit would invert them in dark mode.
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawing = drawing
        context.coordinator.lastKnown = drawing
        canvas.tool = tool
        canvas.delegate = context.coordinator
        canvas.drawingGestureRecognizer.addTarget(context.coordinator, action: #selector(Coordinator.followTouch(_:)))
        if pinchZoom != nil {
            // PencilKit's own zoom: the strokes are redrawn sharp at every size.
            canvas.fitsContent = true
            canvas.isScrollEnabled = true
            canvas.minimumZoomScale = 1
            canvas.maximumZoomScale = 4
            canvas.bouncesZoom = true
            canvas.showsVerticalScrollIndicator = false
            canvas.showsHorizontalScrollIndicator = false
        }
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.cancelsTouchesInView = false
        canvas.addGestureRecognizer(tap)
        canvas.drawingGestureRecognizer.isEnabled = drawingEnabled
        applyZoom(to: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        // Finger or Pencil, as chosen in the tool palette.
        let policy: PKCanvasViewDrawingPolicy = DrawWith(rawValue: drawWithRaw)?.pencilOnly == true ? .pencilOnly : .anyInput
        if canvas.drawingPolicy != policy { canvas.drawingPolicy = policy }
        // Only when the tool really changed (setting it mid-stroke makes lines stutter).
        if !Self.sameTool(canvas.tool, tool) { canvas.tool = tool }
        if canvas.drawingGestureRecognizer.isEnabled != drawingEnabled {
            canvas.drawingGestureRecognizer.isEnabled = drawingEnabled
        }
        applyZoom(to: canvas)
        // Only when the drawing really changed from outside (Undo, Redo, Start
        // again, loading). Comparing with the canvas itself was wrong: in the
        // middle of a stroke or a rub-out the canvas is ahead of SwiftUI, and
        // any redraw then put the old drawing back (erased shapes returned).
        if drawing != context.coordinator.lastKnown {
            // A stroke still going on (a resting palm, or another finger on the
            // page while Undo is tapped) would, when lifted, be added to the
            // drawing from *before* the Undo, bringing undone lines back.
            // Cancel it first: switching the recogniser off and on ends it.
            let pen = canvas.drawingGestureRecognizer
            if pen.state == .began || pen.state == .changed {
                pen.isEnabled = false
                pen.isEnabled = drawingEnabled
            }
            context.coordinator.lastKnown = drawing
            context.coordinator.isUpdatingFromSwiftUI = true
            canvas.drawing = drawing
            context.coordinator.isUpdatingFromSwiftUI = false
        }
    }

    private func applyZoom(to canvas: PKCanvasView) {
        if let pinchZoom {
            let target = min(canvas.maximumZoomScale, max(1, pinchZoom.wrappedValue))
            if !canvas.isZooming, abs(canvas.zoomScale - target) > 0.01 {
                canvas.setZoomScale(target, animated: true)
            }
            return
        }
        guard zoom > 0, canvas.zoomScale != zoom else { return }
        canvas.minimumZoomScale = zoom
        canvas.maximumZoomScale = zoom
        canvas.zoomScale = zoom
        canvas.contentOffset = .zero
    }

    private static func sameTool(_ a: any PKTool, _ b: any PKTool) -> Bool {
        if let a = a as? PKInkingTool, let b = b as? PKInkingTool { return a == b }
        if let a = a as? PKEraserTool, let b = b as? PKEraserTool { return a == b }
        return false
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PaintCanvas
        var isUpdatingFromSwiftUI = false
        /// The drawing both sides last agreed on.
        var lastKnown = PKDrawing()

        init(parent: PaintCanvas) { self.parent = parent }
        
        /// Lets Bubbles' eyes follow the pen while the child draws.
        @objc func followTouch(_ gesture: UIGestureRecognizer) {
            switch gesture.state {
            case .began, .changed: parent.onTouch(gesture.location(in: gesture.view))
            default: parent.onTouch(nil)
            }
        }
        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let onTap = parent.onTap, let view = gesture.view as? UIScrollView else { return }
            // Points in the scroll view include its scroll; divide out the zoom.
            let p = gesture.location(in: view)
            onTap(CGPoint(x: p.x / max(0.01, view.zoomScale), y: p.y / max(0.01, view.zoomScale)))
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            parent.onViewport?(scrollView.zoomScale, scrollView.contentOffset)
        }

        // The child pinched: tell SwiftUI (so the zoom buttons know).
        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            parent.onViewport?(scrollView.zoomScale, scrollView.contentOffset)
            guard scrollView.isZooming, let zoom = parent.pinchZoom else { return }
            if abs(zoom.wrappedValue - scrollView.zoomScale) > 0.01 { zoom.wrappedValue = scrollView.zoomScale }
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            guard let zoom = parent.pinchZoom else { return }
            if abs(zoom.wrappedValue - scale) > 0.01 { zoom.wrappedValue = scale }
        }

        func canvasViewDrawingDidChange(_ canvas: PKCanvasView) {
            guard !isUpdatingFromSwiftUI else { return }
            let now = canvas.drawing
            guard now != lastKnown else { return }
            let before = lastKnown
            lastKnown = now
            parent.drawing = now
            parent.onStroke(before)
        }
    }
}

/// A canvas whose page is exactly its own size at 1×, so it can be zoomed
/// and moved about like a real sheet of paper.
final class FittedCanvasView: PKCanvasView {
    var fitsContent = false

    // No iPad three-finger undo / redo swipes on the page: a child's resting
    // hand set them off, and "redo" brought back strokes that were undone or
    // rubbed out. The page's own Undo and Redo buttons do that job.
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
    override var undoManager: UndoManager? { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard fitsContent, zoomScale <= 1.001, bounds.width > 0, contentSize != bounds.size else { return }
        contentSize = bounds.size
    }
}

/// Watches touches without taking them: the first Apple Pencil touch switches
/// the page to Pencil-only drawing (palm rejection), and it's remembered.
final class PencilSpotter: UIGestureRecognizer {
    private let onPencil: () -> Void

    init(onPencil: @escaping () -> Void) {
        self.onPencil = onPencil
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        // Only when nobody has chosen yet: the child's own choice always wins.
        if touches.contains(where: { $0.type == .pencil }), DrawWith.current == .auto {
            DrawWith.current = .pencil
            onPencil()
        }
        // Never "recognise": it only listens.
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

/// What draws on the page: any finger, or only the Apple Pencil (then a
/// resting palm can't make marks, and fingers move and zoom the page).
enum DrawWith: String {
    /// Fingers, until a Pencil is first used.
    case auto, finger, pencil
    static let key = "studio.drawWith"

    var pencilOnly: Bool { self == .pencil }

    static var current: DrawWith {
        get { UserDefaults.standard.string(forKey: key).flatMap(DrawWith.init(rawValue:)) ?? .auto }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}

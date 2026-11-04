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
    /// Called after each stroke with the drawing from *before* it, for Undo.
    /// Where the finger or Pencil is while drawing (canvas points), nil when lifted.
    var onTouch: (CGPoint?) -> Void = { _ in }
    /// Called after each stroke with the drawing from *before* it, for Undo.
    var onStroke: (PKDrawing) -> Void
    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        // Keep colours exactly as picked; PencilKit would invert them in dark mode.
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawing = drawing
        canvas.tool = tool
        canvas.delegate = context.coordinator
        canvas.drawingGestureRecognizer.addTarget(context.coordinator, action: #selector(Coordinator.followTouch(_:)))
        applyZoom(to: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        canvas.tool = tool
        applyZoom(to: canvas)
        if canvas.drawing != drawing {
            // Undo / Start again changed the drawing from outside.
            context.coordinator.isUpdatingFromSwiftUI = true
            canvas.drawing = drawing
            context.coordinator.isUpdatingFromSwiftUI = false
        }
    }

    private func applyZoom(to canvas: PKCanvasView) {
        guard zoom > 0, canvas.zoomScale != zoom else { return }
        canvas.minimumZoomScale = zoom
        canvas.maximumZoomScale = zoom
        canvas.zoomScale = zoom
        canvas.contentOffset = .zero
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PaintCanvas
        var isUpdatingFromSwiftUI = false

        init(parent: PaintCanvas) { self.parent = parent }
        
        /// Lets Bubbles' eyes follow the pen while the child draws.
        @objc func followTouch(_ gesture: UIGestureRecognizer) {
            switch gesture.state {
            case .began, .changed: parent.onTouch(gesture.location(in: gesture.view))
            default: parent.onTouch(nil)
            }
        }
        func canvasViewDrawingDidChange(_ canvas: PKCanvasView) {
            guard !isUpdatingFromSwiftUI, canvas.drawing != parent.drawing else { return }
            let before = parent.drawing
            parent.drawing = canvas.drawing
            parent.onStroke(before)
        }
    }
}

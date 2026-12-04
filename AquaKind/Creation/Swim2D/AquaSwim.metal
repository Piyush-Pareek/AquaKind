#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Shaders for a child's drawn creature swimming in 2D (side view).
// The creature always faces right: head at the right, tail at the left.

/// Distortion: where to read the drawing from for each pixel on screen.
///
/// - box: the creature inside the layer (x, y, width, height), points.
/// - phase: tail-beat angle (radians), advanced faster when swimming hard.
/// - bodyWave: gentle up-down ripple travelling from head to tail (share of height).
/// - tailRoot: where the tail starts, 0…1 from the left (tail) edge.
/// - tailSquash: how much the tail looks shorter as it swings towards or
///   away from you (0…0.5). This is what makes a side-view fish look real.
/// - tailFlick: small up-down flick of the tail tip (share of height).
[[ stitchable ]] float2 aquaSwim(float2 position, float4 box, float phase, float bodyWave,
                                 float tailRoot, float tailSquash, float tailFlick) {
    float2 p = position - box.xy;
    float W = max(box.z, 1.0);
    float H = max(box.w, 1.0);

    // 0 at the head … 1 at the tail; the head stays steady, the back half moves.
    float t = clamp(1.0 - p.x / W, 0.0, 1.0);
    float dy = bodyWave * H * t * t * sin(phase - t * 3.0);

    float sx = p.x;
    float rootX = W * tailRoot;
    if (p.x < rootX) {
        float s = (rootX - p.x) / max(rootX, 1.0);           // 0 at the root … 1 at the tip
        float swing = sin(phase - 1.2);                       // the tail lags the body
        float c = max(0.35, 1.0 - tailSquash * abs(swing));   // foreshortening
        sx = rootX - (rootX - p.x) / c;
        dy += tailFlick * H * s * s * swing;
    }
    return box.xy + float2(sx, p.y - dy);
}

/// Soft underwater light: moving caustic ripples that slide over the
/// creature as it swims (they are fixed to the water, not the creature).
///
/// - world: where this layer is in the tank (points), so the light stays put.
[[ stitchable ]] half4 aquaCaustics(float2 position, half4 color, float time, float2 world, float strength) {
    if (color.a < 0.01) { return color; }
    float2 p = (position + world) * 0.03;
    float v = sin(p.x * 1.7 + time * 1.3)
            + sin(p.y * 2.3 - time * 1.1)
            + sin((p.x + p.y) * 1.3 + time * 0.7);
    float light = pow(saturate(v / 3.0 * 0.5 + 0.5), 5.0) * strength;
    return half4(color.rgb + half3(half(light)) * color.a, color.a);
}

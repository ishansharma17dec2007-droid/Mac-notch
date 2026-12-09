import SwiftUI

/// Authentic MacBook-style notch silhouette with outward concave top fillets ("ears")
/// and inward convex bottom corners.
struct NotchShape: Shape {
    var topEarRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topEarRadius, bottomCornerRadius) }
        set {
            topEarRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()

        let w = rect.width
        let h = rect.height
        guard w > 4, h > 4 else { return path }

        let e = min(topEarRadius, w / 4, h / 2)
        let innerW = max(2, w - 2 * e)
        let b = min(bottomCornerRadius, innerW / 2, max(0, h - e))

        // Top-left outward fillet: (0, 0) -> (e, e)
        path.move(to: CGPoint(x: 0, y: 0))
        path.addCurve(
            to: CGPoint(x: e, y: e),
            control1: CGPoint(x: e * 0.55, y: 0),
            control2: CGPoint(x: e, y: e * 0.45)
        )

        // Left vertical edge down to bottom-left corner
        path.addLine(to: CGPoint(x: e, y: h - b))

        // Bottom-left convex corner: (e, h - b) -> (e + b, h)
        path.addCurve(
            to: CGPoint(x: e + b, y: h),
            control1: CGPoint(x: e, y: h - b * 0.45),
            control2: CGPoint(x: e + b * 0.45, y: h)
        )

        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: w - e - b, y: h))

        // Bottom-right convex corner: (w - e - b, h) -> (w - e, h - b)
        path.addCurve(
            to: CGPoint(x: w - e, y: h - b),
            control1: CGPoint(x: w - e - b * 0.45, y: h),
            control2: CGPoint(x: w - e, y: h - b * 0.45)
        )

        // Right vertical edge up to top-right fillet
        path.addLine(to: CGPoint(x: w - e, y: e))

        // Top-right outward fillet: (w - e, e) -> (w, 0)
        path.addCurve(
            to: CGPoint(x: w, y: 0),
            control1: CGPoint(x: w - e, y: e * 0.45),
            control2: CGPoint(x: w - e * 0.55, y: 0)
        )

        path.closeSubpath()
        return path
    }
}

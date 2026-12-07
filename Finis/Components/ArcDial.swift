import SwiftUI

/// A circular gauge with a gap at the bottom. When interactive, the knob can be dragged
/// along the arc; `onScrub` receives the new fill fraction in `0...1`.
struct ArcDial<Center: View>: View {
    static var sweep: Double { 0.7 }

    let fill: Double
    var tint: Color = Theme.Palette.accent
    var isInteractive = false
    var lineWidth: CGFloat = 3
    var knobDiameter: CGFloat = 14
    var onScrub: (Double) -> Void = { _ in }
    @ViewBuilder var center: Center

    @State private var isScrubbing = false

    private var inset: CGFloat { knobDiameter / 2 }
    private var startAngle: Angle { .degrees(90 + (1 - Self.sweep) * 180) }
    private var clampedFill: Double { min(1, max(0, fill)) }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                center
                    .padding(inset + lineWidth + side * 0.05)
                arc(to: Self.sweep)
                    .stroke(Theme.Palette.track, style: strokeStyle)
                    .rotationEffect(startAngle)
                    .padding(inset)
                arc(to: Self.sweep * clampedFill)
                    .stroke(tint, style: strokeStyle)
                    .rotationEffect(startAngle)
                    .padding(inset)
                    .shadow(color: tint.opacity(0.25), radius: 6)
                if isInteractive {
                    knob(side: side)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
            .frame(width: side, height: side)
            .contentShape(Circle().inset(by: inset).stroke(lineWidth: max(36, knobDiameter * 2)))
            .gesture(scrubGesture(side: side), isEnabled: isInteractive)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var strokeStyle: StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round)
    }

    private func arc(to end: Double) -> some Shape {
        Circle().trim(from: 0, to: end)
    }

    private func knob(side: CGFloat) -> some View {
        Circle()
            .fill(.white)
            .frame(width: knobDiameter, height: knobDiameter)
            .scaleEffect(isScrubbing ? 1.25 : 1)
            .frame(width: side, height: side, alignment: .trailing)
            .rotationEffect(startAngle + .degrees(360 * Self.sweep * clampedFill))
    }

    private func scrubGesture(side: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let fraction = fraction(at: value.location, side: side)
                // Once scrubbing, don't let the knob wrap across the gap to the opposite end.
                let wrapsAcrossGap = isScrubbing && abs(fraction - clampedFill) > 0.5
                withAnimation(.snappy(duration: 0.2)) { isScrubbing = true }
                onScrub(wrapsAcrossGap ? (clampedFill > 0.5 ? 1 : 0) : fraction)
            }
            .onEnded { _ in
                withAnimation(.snappy(duration: 0.2)) { isScrubbing = false }
            }
    }

    private func fraction(at location: CGPoint, side: CGFloat) -> Double {
        let degrees = atan2(location.y - side / 2, location.x - side / 2) * 180 / .pi
        var relative = (degrees - startAngle.degrees).truncatingRemainder(dividingBy: 360)
        if relative < 0 { relative += 360 }
        let arcDegrees = 360 * Self.sweep
        if relative <= arcDegrees { return relative / arcDegrees }
        return relative - arcDegrees < (360 - arcDegrees) / 2 ? 1 : 0
    }
}

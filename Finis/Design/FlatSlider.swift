import SwiftUI

struct FlatSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 1

    @State private var isDragging = false
    private let knobDiameter: CGFloat = 14

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return (min(range.upperBound, max(range.lowerBound, value)) - range.lowerBound) / span
    }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(0, proxy.size.width - knobDiameter)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.Palette.track)
                    .frame(height: 2)
                Capsule()
                    .fill(Theme.Palette.accent)
                    .frame(width: knobDiameter / 2 + travel * fraction, height: 2)
                Circle()
                    .fill(.white)
                    .frame(width: knobDiameter, height: knobDiameter)
                    .scaleEffect(isDragging ? 1.15 : 1)
                    .offset(x: travel * fraction)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let position = (gesture.location.x - knobDiameter / 2) / max(1, travel)
                        update(to: Double(position))
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(height: 20)
        .animation(.snappy(duration: 0.15), value: isDragging)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .rightArrow, .downArrow, .leftArrow]) { press in
            let increases = press.key == .upArrow || press.key == .rightArrow
            nudge(by: increases ? step : -step)
            return .handled
        }
        .accessibilityElement()
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: nudge(by: step)
            case .decrement: nudge(by: -step)
            @unknown default: break
            }
        }
    }

    private func update(to fraction: Double) {
        let clamped = min(1, max(0, fraction))
        let raw = range.lowerBound + clamped * (range.upperBound - range.lowerBound)
        set(range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step)
    }

    private func nudge(by delta: Double) {
        set(value + delta)
    }

    private func set(_ newValue: Double) {
        let clamped = min(range.upperBound, max(range.lowerBound, newValue))
        if clamped != value { value = clamped }
    }
}

import SwiftUI

/// The currency glyph: a flat, lumpy rock with two craters punched through.
struct AsteroidIcon: View {
    var size: CGFloat = 12
    var color: Color = Theme.Palette.asteroid

    var body: some View {
        AsteroidShape()
            .fill(color, style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

nonisolated private struct AsteroidShape: Shape {
    private static let outline: [CGPoint] = [
        CGPoint(x: -0.96, y: 0.12), CGPoint(x: -0.72, y: -0.42), CGPoint(x: -0.18, y: -0.6),
        CGPoint(x: 0.34, y: -0.74), CGPoint(x: 0.8, y: -0.38), CGPoint(x: 0.97, y: 0.08),
        CGPoint(x: 0.66, y: 0.56), CGPoint(x: 0.1, y: 0.66), CGPoint(x: -0.5, y: 0.6)
    ]
    private static let craters: [(center: CGPoint, radius: CGFloat)] = [
        (CGPoint(x: 0.3, y: -0.14), 0.19),
        (CGPoint(x: -0.42, y: 0.2), 0.11)
    ]
    private static let cornerRounding: CGFloat = 0.3

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 2
        func point(_ unit: CGPoint) -> CGPoint {
            CGPoint(x: rect.midX + unit.x * scale, y: rect.midY + unit.y * scale)
        }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        let points = Self.outline.map(point)
        var path = Path()
        for index in points.indices {
            let vertex = points[index]
            let previous = points[(index + points.count - 1) % points.count]
            let next = points[(index + 1) % points.count]
            let entry = lerp(vertex, previous, Self.cornerRounding)
            if index == 0 { path.move(to: entry) } else { path.addLine(to: entry) }
            path.addQuadCurve(to: lerp(vertex, next, Self.cornerRounding), control: vertex)
        }
        path.closeSubpath()
        for crater in Self.craters {
            let center = point(crater.center)
            let radius = crater.radius * scale
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        return path
    }
}

/// An asteroid amount with the glyph, e.g. for prices.
struct AsteroidAmount: View {
    let amount: Int
    var font: Font = Theme.Typography.bodyMedium

    var body: some View {
        HStack(spacing: 5) {
            AsteroidIcon()
            Text(amount.formatted())
                .font(font.monospacedDigit())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(amount) asteroids")
    }
}

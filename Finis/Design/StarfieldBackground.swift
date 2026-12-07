import SwiftUI

struct StarfieldBackground: View {
    var isTwinkling = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let field = Starfield(seed: 0xF1_A1_5E_ED, count: 260, twinkleRatio: 0.12)

    var body: some View {
        ZStack {
            Theme.Palette.background
            nebula
            Canvas { context, size in
                for star in Self.field.staticStars {
                    star.draw(in: &context, size: size, opacity: star.brightness)
                }
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animates)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    for star in Self.field.twinklingStars {
                        star.draw(in: &context, size: size, opacity: animates ? star.twinkle(at: time) : star.brightness)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var animates: Bool { isTwinkling && !reduceMotion }

    private var nebula: some View {
        GeometryReader { proxy in
            let radius = max(proxy.size.width, proxy.size.height)
            ZStack {
                RadialGradient(
                    colors: [Theme.Palette.accent.opacity(0.07), .clear],
                    center: UnitPoint(x: 0.78, y: 0.18),
                    startRadius: 0,
                    endRadius: radius * 0.7
                )
                RadialGradient(
                    colors: [Color(red: 0.55, green: 0.45, blue: 1).opacity(0.05), .clear],
                    center: UnitPoint(x: 0.12, y: 0.92),
                    startRadius: 0,
                    endRadius: radius * 0.6
                )
            }
        }
    }
}

private struct Starfield {
    struct Star {
        let position: CGPoint
        let radius: CGFloat
        let brightness: Double
        let tint: Color
        let period: Double
        let phase: Double

        func twinkle(at time: TimeInterval) -> Double {
            let wave = (sin(time * 2 * .pi / period + phase) + 1) / 2
            return brightness * (0.2 + 0.8 * wave)
        }

        func draw(in context: inout GraphicsContext, size: CGSize, opacity: Double) {
            let center = CGPoint(x: position.x * size.width, y: position.y * size.height)
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(tint.opacity(opacity)))
        }
    }

    let staticStars: [Star]
    let twinklingStars: [Star]

    init(seed: UInt64, count: Int, twinkleRatio: Double) {
        var generator = SplitMix64(seed: seed)
        let tints: [Color] = [.white, .white, .white, Color(red: 0.8, green: 0.9, blue: 1), Color(red: 1, green: 0.93, blue: 0.85)]
        var stars: [Star] = []
        var twinkling: [Star] = []
        for _ in 0..<count {
            let size = Double.random(in: 0...1, using: &generator)
            let radius: CGFloat = size > 0.96 ? 1.3 : size > 0.8 ? 0.9 : 0.6
            let star = Star(
                position: CGPoint(
                    x: Double.random(in: 0...1, using: &generator),
                    y: Double.random(in: 0...1, using: &generator)
                ),
                radius: radius,
                brightness: Double.random(in: 0.25...0.9, using: &generator),
                tint: tints[Int.random(in: 0..<tints.count, using: &generator)],
                period: Double.random(in: 2.5...6, using: &generator),
                phase: Double.random(in: 0...(2 * .pi), using: &generator)
            )
            if Double.random(in: 0...1, using: &generator) < twinkleRatio {
                twinkling.append(star)
            } else {
                stars.append(star)
            }
        }
        staticStars = stars
        twinklingStars = twinkling
    }
}

private struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

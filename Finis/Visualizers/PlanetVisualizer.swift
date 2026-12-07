import FinisCore
import SwiftUI

struct PlanetVisualizer: View {
    let planetID: PlanetID
    var variant: PlanetVariant = .standard
    var isAnimating = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !isAnimating)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let effect = VariantEffect(variant: variant, time: reduceMotion ? 2 : time.truncatingRemainder(dividingBy: 3600))
            switch PlanetAppearance.of(planetID) {
            case let .globe(globe): GlobeView(globe: globe, time: time, effect: effect)
            case let .artwork(artwork): ArtworkView(artwork: artwork, time: time, effect: effect)
            case nil: NeutralSphere()
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private enum Lighting {
    static let direction = (x: -0.5, y: 0.45, z: 0.8)
    static let haloScale = 1.06
}

/// Variant effects run on a wrapped clock whose phases all divide an hour, so animations stay seamless.
private struct VariantEffect {
    let variant: PlanetVariant
    let time: Double

    var index: Float {
        switch variant {
        case .standard: 0
        case .aurora: 1
        case .frost: 2
        case .eclipse: 3
        case .infrared: 4
        case .golden: 5
        }
    }
}

private struct GlobeView: View {
    let globe: PlanetAppearance.Globe
    let time: TimeInterval
    let effect: VariantEffect

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let radius = side / 2 / extent
            if let map = PlanetTextures.image(globe.map, minimumWidth: 2 * .pi * radius * displayScale) {
                ZStack {
                    rings(front: false, side: side, radius: radius)
                    Rectangle().colorEffect(sphere(map: map, side: side, radius: radius))
                    rings(front: true, side: side, radius: radius)
                }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                NeutralSphere()
            }
        }
    }

    private var extent: Double {
        guard let rings = globe.rings else { return Lighting.haloScale }
        let tilt = globe.tilt.radians
        let major = rings.outer
        let minor = rings.outer * abs(sin(globe.inclination.radians))
        let halfWidth = (pow(major * cos(tilt), 2) + pow(minor * sin(tilt), 2)).squareRoot()
        let halfHeight = (pow(major * sin(tilt), 2) + pow(minor * cos(tilt), 2)).squareRoot()
        return max(halfWidth, halfHeight, Lighting.haloScale)
    }

    private func sphere(map: Image, side: CGFloat, radius: CGFloat) -> Shader {
        let rotation = (time / globe.rotationPeriod).truncatingRemainder(dividingBy: 1)
        return ShaderLibrary.planetSphere(
            .float2(side, side),
            .float(radius),
            .float(displayScale),
            .image(map),
            .float(rotation),
            .float2(globe.tilt.radians, globe.inclination.radians),
            .float3(Lighting.direction.x, Lighting.direction.y, Lighting.direction.z),
            .color(globe.atmosphere?.color ?? .clear),
            .float(globe.atmosphere?.strength ?? 0),
            .color(globe.tint?.color ?? .clear),
            .float(globe.tint?.amount ?? 0),
            .float(globe.tint?.haze ?? 0),
            .color(globe.noDataFill ?? .clear),
            .float(globe.exposure),
            .float(effect.index),
            .float(effect.time)
        )
    }

    @ViewBuilder
    private func rings(front: Bool, side: CGFloat, radius: CGFloat) -> some View {
        if let rings = globe.rings,
           let strip = PlanetTextures.image(rings.asset, minimumWidth: (rings.outer - rings.inner) * radius * displayScale) {
            Rectangle().colorEffect(ShaderLibrary.planetRings(
                .float2(side, side),
                .float(radius),
                .float(displayScale),
                .image(strip),
                .float2(rings.inner, rings.outer),
                .float2(globe.tilt.radians, globe.inclination.radians),
                .float(front ? 1 : 0),
                .float(effect.index),
                .float(effect.time)
            ))
        }
    }
}

private struct ArtworkView: View {
    let artwork: PlanetAppearance.Artwork
    let time: TimeInterval
    let effect: VariantEffect

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if effect.variant == .standard {
            canvas
        } else {
            let scale = displayScale, index = effect.index, time = effect.time
            let light = Lighting.direction, haloScale = Lighting.haloScale
            canvas.visualEffect { content, proxy in
                content.colorEffect(ShaderLibrary.planetVariant(
                    .float2(proxy.size),
                    .float(min(proxy.size.width, proxy.size.height) / 2 / haloScale),
                    .float(scale),
                    .float3(light.x, light.y, light.z),
                    .float(index),
                    .float(time)
                ))
            }
        }
    }

    private var canvas: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2 / Lighting.haloScale
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let disk = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

            context.drawLayer { glow in
                glow.addFilter(.blur(radius: radius * 0.05))
                glow.stroke(disk, with: .color(artwork.glow.opacity(0.55)), lineWidth: radius * 0.04)
            }

            let image = context.resolve(Image(artwork.asset))
            let phase = time * 2 * .pi
            let zoom = 1.02 + 0.02 * sin(phase / 47)
            let height = radius / artwork.radius * zoom
            let width = height * image.size.width / max(image.size.height, 1)
            let drift = CGSize(width: radius * 0.012 * sin(phase / 61), height: radius * 0.012 * cos(phase / 53))
            let frame = CGRect(
                x: center.x - artwork.center.x * width + drift.width,
                y: center.y - artwork.center.y * height + drift.height,
                width: width,
                height: height
            )

            context.drawLayer { planet in
                planet.clip(to: disk)
                planet.fill(disk, with: .color(.black))
                planet.draw(image, in: frame)
                planet.stroke(disk, with: .color(artwork.glow.opacity(0.35)), lineWidth: radius * 0.03)
            }
        }
    }
}

private struct NeutralSphere: View {
    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color(white: 0.55), Color(white: 0.18), Color(white: 0.04)],
                    center: UnitPoint(x: 0.3, y: 0.28),
                    startRadius: 0,
                    endRadius: 160
                )
            )
            .scaleEffect(1 / Lighting.haloScale)
            .accessibilityLabel("Uncharted planet")
    }
}

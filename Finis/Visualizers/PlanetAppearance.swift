import FinisCore
import SwiftUI

/// How each planet is drawn. Real bodies wrap an equirectangular map onto the shared sphere shader;
/// exoplanets show a circular crop of their artist's concept.
enum PlanetAppearance {
    case globe(Globe)
    case artwork(Artwork)

    struct Globe {
        var map: String
        /// Seconds per visual turn; negative values spin retrograde.
        var rotationPeriod: Double
        var tilt: Angle
        /// Tips the north pole toward the viewer (negative shows the south pole).
        var inclination: Angle
        var atmosphere: Glow?
        var tint: Tint?
        var exposure: Double
        /// Replaces never-imaged (black) regions of the map.
        var noDataFill: Color?
        var rings: Rings?
    }

    struct Glow {
        var color: Color
        var strength: Double
    }

    /// Recolors the map toward `color`; `haze` flattens surface detail into a uniform veil.
    struct Tint {
        var color: Color
        var amount: Double
        var haze: Double = 0
    }

    struct Rings {
        var asset: String
        /// Inner and outer ring radii in planet radii.
        var inner: Double
        var outer: Double
    }

    struct Artwork {
        var asset: String
        /// Crop center as a fraction of the image size and radius as a fraction of the image height,
        /// framing the planet disk (TRAPPIST-1e's is wider to keep its star behind the dark planet).
        var center: UnitPoint
        var radius: Double
        var glow: Color
        /// Adds sphere shading for art that isn't already a lit globe.
        var shading: Double = 0
    }

    static func of(_ id: PlanetID) -> PlanetAppearance? {
        registry[id]
    }

    private static let registry: [PlanetID: PlanetAppearance] = [
        .mercury: globe("mercury-map", period: 150, fill: gray(0.4)),
        .venus: globe(
            "venus-map", period: -220, tilt: 3,
            atmosphere: Glow(color: rgb(0.98, 0.94, 0.84), strength: 0.7),
            tint: Tint(color: rgb(0.92, 0.88, 0.78), amount: 0.88, haze: 0.75)
        ),
        .earth: globe("earth-map", period: 120, tilt: 23.4, atmosphere: Glow(color: rgb(0.42, 0.66, 1), strength: 0.9)),
        .moon: globe("moon-map", period: 200),
        .mars: globe("mars-map", period: 125, tilt: 25.2, atmosphere: Glow(color: rgb(0.95, 0.62, 0.48), strength: 0.35)),
        .vesta: globe("vesta-map", period: 160, tilt: 29, exposure: 1.3, fill: gray(0.33)),
        .ceres: globe("ceres-map", period: 170, tilt: 4, exposure: 0.8, fill: gray(0.5)),
        .jupiter: globe("jupiter-map", period: 70, tilt: 3.1, atmosphere: Glow(color: rgb(0.92, 0.86, 0.76), strength: 0.3)),
        .io: globe("io-map", period: 180),
        .europa: globe("europa-map", period: 200, tint: Tint(color: rgb(0.57, 0.5, 0.39), amount: 0.7), fill: gray(0.59)),
        .ganymede: globe(
            "ganymede-map", period: 210,
            tint: Tint(color: rgb(0.55, 0.46, 0.37), amount: 0.75), exposure: 1.4, fill: gray(0.31)
        ),
        .callisto: globe(
            "callisto-map", period: 220,
            tint: Tint(color: rgb(0.5, 0.45, 0.4), amount: 0.75), exposure: 1.6, fill: gray(0.24)
        ),
        .saturn: globe(
            "saturn-map", period: 80, tilt: 12, inclination: 20,
            atmosphere: Glow(color: rgb(0.95, 0.88, 0.7), strength: 0.25),
            rings: Rings(asset: "saturn-rings", inner: 1.24, outer: 2.33)
        ),
        .enceladus: globe("enceladus-map", period: 160, tint: Tint(color: rgb(0.62, 0.63, 0.66), amount: 0.5), exposure: 1.25),
        .titan: globe(
            "titan-map", period: 240,
            atmosphere: Glow(color: rgb(0.96, 0.68, 0.32), strength: 1),
            tint: Tint(color: rgb(0.82, 0.62, 0.3), amount: 0.92, haze: 0.85)
        ),
        .uranus: globe("uranus-map", period: -100, tilt: 82, atmosphere: Glow(color: rgb(0.72, 0.92, 0.95), strength: 0.45)),
        .neptune: globe("neptune-map", period: 90, tilt: 28.3, atmosphere: Glow(color: rgb(0.42, 0.6, 1), strength: 0.45)),
        .triton: globe("triton-map", period: 200, inclination: -45, fill: rgb(0.52, 0.53, 0.43)),
        .pluto: globe(
            "pluto-map", period: -180, tilt: 30, inclination: 25,
            atmosphere: Glow(color: rgb(0.6, 0.75, 1), strength: 0.18), fill: rgb(0.62, 0.52, 0.43)
        ),
        .charon: globe("charon-map", period: -180, tilt: 30, inclination: 25, tint: Tint(color: rgb(0.63, 0.58, 0.55), amount: 0.5), fill: gray(0.5)),
        .proximaB: .artwork(Artwork(
            asset: "proxima-b-art", center: UnitPoint(x: 0.605, y: 0.78), radius: 0.215,
            glow: rgb(1, 0.55, 0.35), shading: 0.85
        )),
        .trappist1e: .artwork(Artwork(
            asset: "trappist-1e-art", center: UnitPoint(x: 0.72, y: 0.68), radius: 0.25, glow: rgb(1, 0.45, 0.28)
        )),
        .cancri55e: .artwork(Artwork(
            asset: "55-cancri-e-art", center: UnitPoint(x: 0.711, y: 0.455), radius: 0.415, glow: rgb(0.45, 0.65, 1)
        )),
        .kepler186f: .artwork(Artwork(
            asset: "kepler-186f-art", center: UnitPoint(x: 0.715, y: 0.434), radius: 0.434, glow: rgb(0.78, 0.86, 1)
        )),
        .kepler452b: .artwork(Artwork(
            asset: "kepler-452b-art", center: UnitPoint(x: 0.745, y: 0.503), radius: 0.45, glow: rgb(0.82, 0.88, 1)
        ))
    ]

    private static func globe(
        _ map: String,
        period: Double,
        tilt: Double = 0,
        inclination: Double = 0,
        atmosphere: Glow? = nil,
        tint: Tint? = nil,
        exposure: Double = 1,
        fill: Color? = nil,
        rings: Rings? = nil
    ) -> PlanetAppearance {
        .globe(Globe(
            map: map,
            rotationPeriod: period,
            tilt: .degrees(tilt),
            inclination: .degrees(inclination),
            atmosphere: atmosphere,
            tint: tint,
            exposure: exposure,
            noDataFill: fill,
            rings: rings
        ))
    }

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red, green: green, blue: blue)
    }

    private static func gray(_ white: Double) -> Color {
        Color(white: white)
    }
}

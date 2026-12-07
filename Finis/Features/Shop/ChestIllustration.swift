import FinisCore
import SwiftUI

extension ChestTier {
    var color: Color {
        switch self {
        case .supplyPod: Theme.Rarity.rare
        case .expeditionCache: Theme.Rarity.epic
        case .deepSpaceVault: Theme.Rarity.legendary
        }
    }

    var tagline: String {
        switch self {
        case .supplyPod: "A quick drop from orbit"
        case .expeditionCache: "Salvage from a long voyage"
        case .deepSpaceVault: "Sealed in the outer dark"
        }
    }
}

/// A flat, tier-colored container drawn with shapes.
struct ChestIllustration: View {
    let tier: ChestTier

    var body: some View {
        drawing
            .frame(width: 112, height: 92)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var drawing: some View {
        switch tier {
        case .supplyPod: SupplyPod(color: tier.color)
        case .expeditionCache: ExpeditionCache(color: tier.color)
        case .deepSpaceVault: DeepSpaceVault(color: tier.color)
        }
    }
}

private let lineWidth: CGFloat = 1.5

private struct SupplyPod: View {
    let color: Color

    var body: some View {
        ZStack {
            HStack(spacing: 40) {
                leg.rotationEffect(.degrees(18), anchor: .top)
                leg.rotationEffect(.degrees(-18), anchor: .top)
            }
            .offset(y: 26)
            Capsule()
                .fill(color.opacity(0.14))
                .overlay(Capsule().strokeBorder(color, lineWidth: lineWidth))
                .frame(width: 80, height: 46)
            HStack(spacing: 34) {
                seam
                seam
            }
            Circle()
                .fill(color.opacity(0.3))
                .overlay(Circle().strokeBorder(color, lineWidth: lineWidth))
                .frame(width: 18, height: 18)
        }
    }

    private var leg: some View {
        Capsule().fill(color.opacity(0.7)).frame(width: 2, height: 14)
    }

    private var seam: some View {
        Rectangle().fill(color.opacity(0.5)).frame(width: 1, height: 46)
    }
}

private struct ExpeditionCache: View {
    let color: Color

    var body: some View {
        VStack(spacing: -lineWidth) {
            UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10, style: .continuous)
                .fill(color.opacity(0.22))
                .overlay(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10, style: .continuous).strokeBorder(color, lineWidth: lineWidth))
                .frame(width: 84, height: 22)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(color, lineWidth: lineWidth))
                .frame(width: 84, height: 40)
        }
        .overlay {
            HStack(spacing: 46) {
                strap
                strap
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 12, height: 15)
                .overlay(Circle().fill(.black.opacity(0.6)).frame(width: 3, height: 3).offset(y: 1))
                .offset(y: 1)
        }
    }

    private var strap: some View {
        Rectangle().fill(color.opacity(0.55)).frame(width: 6, height: 60)
    }
}

private struct DeepSpaceVault: View {
    let color: Color

    var body: some View {
        ZStack {
            Hexagon()
                .fill(color.opacity(0.14))
                .overlay(Hexagon().stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round)))
                .frame(width: 84, height: 74)
            Hexagon()
                .stroke(color.opacity(0.35), lineWidth: 1)
                .frame(width: 70, height: 61)
            Circle()
                .strokeBorder(color, lineWidth: lineWidth)
                .frame(width: 34, height: 34)
            ForEach(0..<6) { index in
                Capsule()
                    .fill(color.opacity(0.8))
                    .frame(width: 1.5, height: 5)
                    .offset(y: -11)
                    .rotationEffect(.degrees(Double(index) * 60))
            }
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
        }
    }
}

nonisolated private struct Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.width * 0.25
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

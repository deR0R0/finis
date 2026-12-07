import FinisCore
import SwiftUI

struct PlanetCredit: Decodable, Identifiable {
    let asset: String
    let body: String
    let title: String
    let credit: String
    let license: String
    let sourceURL: URL

    var id: String { asset }

    static let all: [PlanetCredit] = {
        guard let url = Bundle.main.url(forResource: "PlanetCredits", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let credits = try? JSONDecoder().decode([PlanetCredit].self, from: data) else { return [] }
        let order = Dictionary(uniqueKeysWithValues: PlanetCatalog.all.enumerated().map { ($1.id.rawValue, $0) })
        return credits.sorted {
            (order[$0.body] ?? .max, $0.asset) < (order[$1.body] ?? .max, $1.asset)
        }
    }()
}

struct PlanetCreditsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Image credits")
                    .font(Theme.Typography.title)
                    .tracking(Theme.Typography.headingTracking)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.secondary)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Theme.Spacing.large)
            Hairline()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(PlanetCredit.all) { credit in
                        row(credit)
                        Hairline()
                    }
                }
                .padding(.horizontal, Theme.Spacing.large)
            }
            .scrollIndicators(.never)
        }
        .frame(width: 520, height: 560)
        .background(Theme.Palette.background)
        .foregroundStyle(Theme.Palette.primaryText)
        .tint(Theme.Palette.accent)
        .preferredColorScheme(.dark)
    }

    private func row(_ credit: PlanetCredit) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Link(credit.title, destination: credit.sourceURL)
                .font(Theme.Typography.bodyMedium)
            Text(credit.credit)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.secondaryText)
            Text(credit.license)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.tertiaryText)
        }
        .padding(.vertical, Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

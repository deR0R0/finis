import FinisCore
import SwiftUI

/// This month's completed sessions as a field of small planets, one per session.
struct GalaxyView: View {
    @State private var month = Date()

    var body: some View {
        ScrollView {
            GalaxyContent(month: $month)
                .padding(.horizontal, Theme.Spacing.xLarge)
                .padding(.top, Theme.Layout.titleBarInset + Theme.Spacing.small)
                .padding(.bottom, Theme.Spacing.large)
        }
        .scrollIndicators(.never)
    }
}

struct GalaxyContent: View {
    @Binding var month: Date
    var now = Date()

    @Environment(HistoryModel.self) private var history

    private var calendar: Calendar { history.calendar }
    private var isCurrentMonth: Bool { calendar.isDate(month, equalTo: now, toGranularity: .month) }

    var body: some View {
        let records = history.records(inMonthOf: month)
        VStack(alignment: .leading, spacing: Theme.Spacing.large) {
            header(SessionSummary(records))
            if records.isEmpty {
                GalaxyEmptyState(isCurrentMonth: isCurrentMonth)
            } else {
                GalaxyGrid(records: records)
            }
        }
    }

    private func header(_ summary: SessionSummary) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xSmall) {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(Theme.Typography.pageTitle)
                    .tracking(Theme.Typography.headingTracking)
                    .contentTransition(.opacity)
                HStack(spacing: Theme.Spacing.small) {
                    Text(summary.sessionCount == 1 ? "1 session" : "\(summary.sessionCount) sessions")
                    Text("·").foregroundStyle(Theme.Palette.tertiaryText)
                    Text(DurationFormat.label(summary.focusedTime))
                    Text("·").foregroundStyle(Theme.Palette.tertiaryText)
                    AsteroidIcon(size: 11)
                    Text(summary.asteroidsEarned.formatted())
                }
                .font(Theme.Typography.body.monospacedDigit())
                .foregroundStyle(Theme.Palette.secondaryText)
            }
            Spacer()
            HStack(spacing: Theme.Spacing.xSmall) {
                monthButton("chevron.left", label: "Previous month", offset: -1)
                monthButton("chevron.right", label: "Next month", offset: 1)
                    .disabled(isCurrentMonth)
            }
        }
    }

    private func monthButton(_ symbol: String, label: String, offset: Int) -> some View {
        Button {
            guard let target = calendar.date(byAdding: .month, value: offset, to: month) else { return }
            withAnimation(.smooth(duration: 0.3)) { month = min(target, now) }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 30, height: 30)
        }
        .buttonStyle(.ghost)
        .accessibilityLabel(label)
    }
}

private struct GalaxyGrid: View {
    let records: [SessionRecord]

    private let columns = [GridItem(.adaptive(minimum: 44, maximum: 52), spacing: Theme.Spacing.small)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.Spacing.small) {
            ForEach(records) { record in
                GalaxyTile(record: record)
            }
        }
        .padding(Theme.Spacing.medium)
        .background(Theme.Palette.fill, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .hairlineBorder(cornerRadius: Theme.Radius.large)
    }
}

/// One session. The planet is a still frame and only spins while hovered.
private struct GalaxyTile: View {
    let record: SessionRecord

    @State private var isHovered = false

    private var summary: String {
        let when = record.completedAt.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
        return "\(record.collectible.displayName) · \(when) · \(DurationFormat.label(record.duration)) · +\(record.asteroidsEarned) asteroids"
    }

    var body: some View {
        PlanetVisualizer(planetID: record.collectible.planet, variant: record.collectible.variant, isAnimating: isHovered)
            .padding(4)
            .scaleEffect(isHovered ? 1.12 : 1)
            .background {
                Circle()
                    .fill(isHovered ? Theme.Palette.hoverFill : .clear)
            }
            .contentShape(Circle())
            .onHover { isHovered = $0 }
            .animation(.snappy(duration: 0.2), value: isHovered)
            .help(summary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(summary)
    }
}

private struct GalaxyEmptyState: View {
    let isCurrentMonth: Bool

    var body: some View {
        VStack(spacing: Theme.Spacing.medium) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(Theme.Palette.secondaryText)
                .frame(width: 44, height: 44)
                .hairlineBorder(Theme.Palette.strongHairline, cornerRadius: Theme.Radius.large)
            Text(isCurrentMonth ? "Your galaxy is waiting" : "A quiet month")
                .font(Theme.Typography.title)
                .tracking(Theme.Typography.headingTracking)
            Text(isCurrentMonth ? "Each focus session you complete this month adds a planet here." : "No focus sessions were completed this month.")
                .font(Theme.Typography.body)
                .foregroundStyle(Theme.Palette.secondaryText)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }
}

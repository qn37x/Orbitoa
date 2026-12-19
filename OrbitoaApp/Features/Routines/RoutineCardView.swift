import SwiftUI

/// Card representing a user's persisted `RoutineTemplate` with cadence pills and active toggle.
public struct RoutineCardView: View {
    private enum NavigationMode {
        case callback((UUID) -> Void)
        case destination(RoutinesViewModel)
    }

    public let routine: RoutineTemplate
    public let onToggleActive: () -> Void
    private let navigationMode: NavigationMode?

    public init(
        routine: RoutineTemplate,
        onToggleActive: @escaping () -> Void
    ) {
        self.routine = routine
        self.onToggleActive = onToggleActive
        self.navigationMode = nil
    }

    public init(
        routine: RoutineTemplate,
        viewModel: RoutinesViewModel,
        onSelectRoutine: ((UUID) -> Void)?,
        onToggleActive: @escaping () -> Void
    ) {
        self.routine = routine
        self.onToggleActive = onToggleActive
        if let onSelectRoutine {
            self.navigationMode = .callback(onSelectRoutine)
        } else {
            self.navigationMode = .destination(viewModel)
        }
    }

    private var weekdayLabel: String {
        RoutinesCatalogEngine.formatWeekdays(routine.weekdays)
    }

    private var durationLabel: String {
        RoutinesCatalogEngine.formatDuration(max(1, routine.totalDurationMinutes))
    }

    private var stepCountLabel: String {
        let count = routine.steps.count
        return count == 1 ? "1 step" : "\(count) steps"
    }

    public var body: some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            leadingNavigationArea
            activeToggleButton
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
        .opacity(routine.isActive ? 1.0 : 0.78)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var leadingNavigationArea: some View {
        switch navigationMode {
        case .none:
            leadingContent
        case let .callback(onSelect):
            Button {
                onSelect(routine.id)
            } label: {
                leadingContent
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens \(routine.title) details")
        case let .destination(viewModel):
            NavigationLink {
                RoutineDetailView(routine: routine, viewModel: viewModel)
            } label: {
                leadingContent
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens \(routine.title) details")
        }
    }

    private var leadingContent: some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: routine.emoji, color: routine.badgeColor, size: 48)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                titleAndSectionRow
                if !routine.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(routine.summary)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                metadataPillsRow
            }

            Spacer(minLength: OrbitoaSpacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var titleAndSectionRow: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Text(routine.title)
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .multilineTextAlignment(.leading)
                .lineLimit(2)

            if routine.isBuiltIn {
                Text("BUILT-IN")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
        }
    }

    private var metadataPillsRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: OrbitoaSpacing.xs) {
                metaPill(text: routine.section.displayTitle, systemImage: routine.section.systemImage)
                metaPill(text: "\(stepCountLabel) · \(durationLabel)", systemImage: "clock")
                metaPill(text: weekdayLabel, systemImage: "calendar")
            }
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    metaPill(text: routine.section.displayTitle, systemImage: routine.section.systemImage)
                    metaPill(text: "\(stepCountLabel) · \(durationLabel)", systemImage: "clock")
                }
                metaPill(text: weekdayLabel, systemImage: "calendar")
            }
        }
        .padding(.top, 2)
    }

    private func metaPill(text: String, systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.caption2.weight(.semibold))
                .accessibilityHidden(true)
            Text(text)
                .font(OrbitoaTypography.caption)
                .lineLimit(1)
        }
        .foregroundStyle(OrbitoaColor.secondaryInk)
        .padding(.horizontal, OrbitoaSpacing.xs)
        .padding(.vertical, 4)
        .background(OrbitoaColor.canvas, in: Capsule())
    }

    private var activeToggleButton: some View {
        Button(action: onToggleActive) {
            Text(routine.isActive ? "Active" : "Paused")
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(routine.isActive ? OrbitoaColor.invertedInk : OrbitoaColor.secondaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minWidth: 64, minHeight: 44)
                .background(
                    routine.isActive ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(routine.title) status")
        .accessibilityValue(routine.isActive ? "Active" : "Paused")
        .accessibilityHint("Double tap to toggle routine active state")
    }
}

/// Curated catalog template card displayed in the Explore Templates section.
public struct RoutineBlueprintCardView: View {
    public let blueprint: RoutineLibraryTemplate
    public let isAdopted: Bool
    public let onAdopt: () -> Void

    public init(
        blueprint: RoutineLibraryTemplate,
        isAdopted: Bool,
        onAdopt: @escaping () -> Void
    ) {
        self.blueprint = blueprint
        self.isAdopted = isAdopted
        self.onAdopt = onAdopt
    }

    public var body: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: blueprint.emoji, color: blueprint.badgeColor, size: 46)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text(blueprint.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)

                Text(blueprint.summary)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(metadataSummary)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onAdopt) {
                HStack(spacing: 4) {
                    Image(systemName: isAdopted ? "doc.on.doc" : "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text(isAdopted ? "Copy" : "Add")
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minWidth: 64, minHeight: 44)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isAdopted ? "Add copy of \(blueprint.title)" : "Adopt \(blueprint.title)")
            .accessibilityHint("Adds this template to your routines")
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
    }

    private var metadataSummary: String {
        let duration = RoutinesCatalogEngine.formatDuration(blueprint.totalDurationMinutes)
        let stepsCount = blueprint.steps.count
        let section = blueprint.section.displayTitle.capitalized
        return "\(section) · \(stepsCount) steps · \(duration) · \(blueprint.formattedWeekdays)"
    }
}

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
        HStack(alignment: .top, spacing: LiviiSpacing.sm) {
            leadingNavigationArea
            activeToggleButton
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liviiCardStyle()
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
        HStack(alignment: .top, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(icon: routine.emoji, color: routine.badgeColor, size: 48)

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                titleAndSectionRow
                if !routine.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(routine.summary)
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                metadataPillsRow
            }

            Spacer(minLength: LiviiSpacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var titleAndSectionRow: some View {
        HStack(spacing: LiviiSpacing.xs) {
            Text(routine.title)
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .multilineTextAlignment(.leading)
                .lineLimit(2)

            if routine.isBuiltIn {
                Text("BUILT-IN")
                    .font(LiviiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(LiviiColor.periwinkleAccent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(LiviiColor.lavenderSurface, in: Capsule())
            }
        }
    }

    private var metadataPillsRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: LiviiSpacing.xs) {
                metaPill(text: routine.section.displayTitle, systemImage: routine.section.systemImage)
                metaPill(text: "\(stepCountLabel) · \(durationLabel)", systemImage: "clock")
                metaPill(text: weekdayLabel, systemImage: "calendar")
            }
            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                HStack(spacing: LiviiSpacing.xs) {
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
                .font(LiviiTypography.caption)
                .lineLimit(1)
        }
        .foregroundStyle(LiviiColor.secondaryInk)
        .padding(.horizontal, LiviiSpacing.xs)
        .padding(.vertical, 4)
        .background(LiviiColor.canvas, in: Capsule())
    }

    private var activeToggleButton: some View {
        Button(action: onToggleActive) {
            Text(routine.isActive ? "Active" : "Paused")
                .font(LiviiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(routine.isActive ? LiviiColor.invertedInk : LiviiColor.secondaryInk)
                .padding(.horizontal, LiviiSpacing.sm)
                .frame(minWidth: 64, minHeight: 44)
                .background(
                    routine.isActive ? LiviiColor.periwinkleAccent : LiviiColor.lavenderSurface,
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
        HStack(alignment: .center, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(icon: blueprint.emoji, color: blueprint.badgeColor, size: 46)

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text(blueprint.title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(1)

                Text(blueprint.summary)
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(metadataSummary)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.tertiaryInk)
            }

            Spacer(minLength: LiviiSpacing.xs)

            Button(action: onAdopt) {
                HStack(spacing: 4) {
                    Image(systemName: isAdopted ? "doc.on.doc" : "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text(isAdopted ? "Copy" : "Add")
                        .font(LiviiTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.sm)
                .frame(minWidth: 64, minHeight: 44)
                .background(LiviiColor.lavenderSurface, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isAdopted ? "Add copy of \(blueprint.title)" : "Adopt \(blueprint.title)")
            .accessibilityHint("Adds this template to your routines")
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liviiCardStyle()
    }

    private var metadataSummary: String {
        let duration = RoutinesCatalogEngine.formatDuration(blueprint.totalDurationMinutes)
        let stepsCount = blueprint.steps.count
        let section = blueprint.section.displayTitle.capitalized
        return "\(section) · \(stepsCount) steps · \(duration) · \(blueprint.formattedWeekdays)"
    }
}

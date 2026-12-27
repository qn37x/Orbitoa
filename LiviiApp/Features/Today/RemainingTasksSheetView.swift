import SwiftUI

/// Interactive remaining-tasks rescheduler sheet for moving incomplete tasks to tomorrow or another date.
public struct RemainingTasksSheetView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTaskIDs: Set<UUID>
    @State private var isShowingMoreOptions = false
    @State private var customTargetDate: Date
    @State private var customTargetSection: TimeOfDaySection = .morning

    public let tasks: [LiviiTask]
    public let referenceDate: Date
    public let calendar: Calendar
    public let onMoveTasksToDate: ([LiviiTask], Date, TimeOfDaySection?) -> Void

    public init(
        tasks: [LiviiTask],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        onMoveTasksToDate: @escaping ([LiviiTask], Date, TimeOfDaySection?) -> Void
    ) {
        self.tasks = tasks
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.onMoveTasksToDate = onMoveTasksToDate
        _selectedTaskIDs = State(initialValue: Set(tasks.map(\.id)))
        let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: referenceDate))
            ?? referenceDate
        _customTargetDate = State(initialValue: nextDay)
    }

    private var selectedTasks: [LiviiTask] {
        tasks.filter { selectedTaskIDs.contains($0.id) }
    }

    private var selectedCount: Int {
        selectedTasks.count
    }

    private var tomorrowDate: Date {
        let base = calendar.startOfDay(for: referenceDate)
        return calendar.date(byAdding: .day, value: 1, to: base) ?? base
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.md)
                .padding(.bottom, LiviiSpacing.xs)

            if tasks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
                        Text(selectionHeadline)
                            .font(LiviiTypography.sectionHeading)
                            .foregroundStyle(LiviiColor.primaryInk)
                            .padding(.bottom, LiviiSpacing.xxs)

                        ForEach(tasks) { task in
                            selectableTaskRow(for: task)
                        }
                    }
                    .padding(.horizontal, LiviiSpacing.md)
                    .padding(.top, LiviiSpacing.xs)
                    .padding(.bottom, LiviiSpacing.lg)
                }

                footerActions
                    .padding(.horizontal, LiviiSpacing.md)
                    .padding(.top, LiviiSpacing.xs)
                    .padding(.bottom, LiviiSpacing.md)
            }
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingMoreOptions) {
            moreOptionsSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var selectionHeadline: String {
        if selectedCount == 0 {
            return "Select tasks to move"
        }
        return "Move \(selectedCount) to tomorrow?"
    }

    private var headerBar: some View {
        HStack(alignment: .center) {
            Text("Remaining tasks")
                .font(LiviiTypography.displayTitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 38, height: 38)
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close remaining tasks")
        }
    }

    private func selectableTaskRow(for task: LiviiTask) -> some View {
        let isSelected = selectedTaskIDs.contains(task.id)
        return Button {
            toggleSelection(for: task.id)
        } label: {
            HStack(spacing: LiviiSpacing.sm) {
                LiviiIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text("\(task.section.menuTitle) • \(task.formattedDuration)")
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                Spacer(minLength: LiviiSpacing.xs)

                Image(systemName: isSelected ? "checkmark" : "")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LiviiColor.invertedInk)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(isSelected ? LiviiColor.warmCream : Color.clear)
                    )
                    .overlay(
                        Circle().strokeBorder(
                            isSelected ? LiviiColor.warmCream : LiviiColor.tertiaryInk,
                            lineWidth: 1.6
                        )
                    )
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, 14)
            .background(
                LiviiColor.oledSurface,
                in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? LiviiColor.warmCream.opacity(0.45) : LiviiColor.hairlineBorder,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(task.title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var footerActions: some View {
        VStack(spacing: LiviiSpacing.xs) {
            Button {
                onMoveTasksToDate(selectedTasks, tomorrowDate, nil)
                dismiss()
            } label: {
                Text("Move to tomorrow (\(selectedCount))")
                    .font(LiviiTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? LiviiColor.cosmicLatteInk : LiviiColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(
                        selectedCount > 0 ? LiviiColor.cosmicLatte : LiviiColor.oledElevated,
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                isShowingMoreOptions = true
            } label: {
                Text("More options to move (\(selectedCount))")
                    .font(LiviiTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? LiviiColor.primaryInk : LiviiColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(LiviiColor.oledElevated, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                dismiss()
            } label: {
                Text("I'm done reviewing")
                    .font(LiviiTypography.chipLabel)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: LiviiSpacing.md) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 42))
                .foregroundStyle(LiviiColor.warmCream)
            Text("Nothing left to reschedule")
                .font(LiviiTypography.sectionHeading)
                .foregroundStyle(LiviiColor.primaryInk)
            Text("All tasks for this day are already complete.")
                .font(LiviiTypography.bodyRegular)
                .foregroundStyle(LiviiColor.secondaryInk)
            Spacer()
            Button { dismiss() } label: {
                Text("I'm done reviewing")
                    .font(LiviiTypography.ctaLabel)
                    .foregroundStyle(LiviiColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(LiviiColor.cosmicLatte, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.bottom, LiviiSpacing.md)
        }
    }

    private var moreOptionsSheet: some View {
        VStack(spacing: LiviiSpacing.md) {
            HStack {
                Text("Choose destination")
                    .font(LiviiTypography.modalNavTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                Spacer()
                Button { isShowingMoreOptions = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LiviiColor.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.top, LiviiSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: LiviiSpacing.md) {
                    DatePicker("Target date", selection: $customTargetDate, displayedComponents: [.date])
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(LiviiColor.warmCream)
                        .padding(LiviiSpacing.xs)
                        .background(
                            LiviiColor.oledSurface,
                            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                        )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: LiviiSpacing.xs) {
                            ForEach(TimeOfDaySection.allCases) { section in
                                let isChosen = customTargetSection == section
                                Button { customTargetSection = section } label: {
                                    Text(section.menuTitle)
                                        .font(LiviiTypography.chipLabel)
                                        .foregroundStyle(
                                            isChosen ? LiviiColor.cosmicLatteInk : LiviiColor.primaryInk
                                        )
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(
                                            isChosen ? LiviiColor.cosmicLatte : LiviiColor.oledElevated,
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        onMoveTasksToDate(selectedTasks, customTargetDate, customTargetSection)
                        isShowingMoreOptions = false
                        dismiss()
                    } label: {
                        Text("Move \(selectedCount) task\(selectedCount == 1 ? "" : "s")")
                            .font(LiviiTypography.ctaLabel)
                            .foregroundStyle(LiviiColor.cosmicLatteInk)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(LiviiColor.cosmicLatte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.bottom, LiviiSpacing.lg)
            }
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
    }

    private func toggleSelection(for id: UUID) {
        if selectedTaskIDs.contains(id) {
            selectedTaskIDs.remove(id)
        } else {
            selectedTaskIDs.insert(id)
        }
    }
}

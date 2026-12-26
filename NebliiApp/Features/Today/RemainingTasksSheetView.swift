import SwiftUI

/// Interactive remaining-tasks rescheduler sheet for moving incomplete tasks to tomorrow or another date.
public struct RemainingTasksSheetView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTaskIDs: Set<UUID>
    @State private var isShowingMoreOptions = false
    @State private var customTargetDate: Date
    @State private var customTargetSection: TimeOfDaySection = .morning

    public let tasks: [NebliiTask]
    public let referenceDate: Date
    public let calendar: Calendar
    public let onMoveTasksToDate: ([NebliiTask], Date, TimeOfDaySection?) -> Void

    public init(
        tasks: [NebliiTask],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        onMoveTasksToDate: @escaping ([NebliiTask], Date, TimeOfDaySection?) -> Void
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

    private var selectedTasks: [NebliiTask] {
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
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.xs)

            if tasks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                        Text(selectionHeadline)
                            .font(NebliiTypography.sectionHeading)
                            .foregroundStyle(NebliiColor.primaryInk)
                            .padding(.bottom, NebliiSpacing.xxs)

                        ForEach(tasks) { task in
                            selectableTaskRow(for: task)
                        }
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.top, NebliiSpacing.xs)
                    .padding(.bottom, NebliiSpacing.lg)
                }

                footerActions
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.top, NebliiSpacing.xs)
                    .padding(.bottom, NebliiSpacing.md)
            }
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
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
                .font(NebliiTypography.displayTitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 38, height: 38)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close remaining tasks")
        }
    }

    private func selectableTaskRow(for task: NebliiTask) -> some View {
        let isSelected = selectedTaskIDs.contains(task.id)
        return Button {
            toggleSelection(for: task.id)
        } label: {
            HStack(spacing: NebliiSpacing.sm) {
                NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text("\(task.section.menuTitle) • \(task.formattedDuration)")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer(minLength: NebliiSpacing.xs)

                Image(systemName: isSelected ? "checkmark" : "")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(NebliiColor.invertedInk)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(isSelected ? NebliiColor.warmCream : Color.clear)
                    )
                    .overlay(
                        Circle().strokeBorder(
                            isSelected ? NebliiColor.warmCream : NebliiColor.tertiaryInk,
                            lineWidth: 1.6
                        )
                    )
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, 14)
            .background(
                NebliiColor.oledSurface,
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? NebliiColor.warmCream.opacity(0.45) : NebliiColor.hairlineBorder,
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
        VStack(spacing: NebliiSpacing.xs) {
            Button {
                onMoveTasksToDate(selectedTasks, tomorrowDate, nil)
                dismiss()
            } label: {
                Text("Move to tomorrow (\(selectedCount))")
                    .font(NebliiTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? NebliiColor.cosmicLatteInk : NebliiColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(
                        selectedCount > 0 ? NebliiColor.cosmicLatte : NebliiColor.oledElevated,
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                isShowingMoreOptions = true
            } label: {
                Text("More options to move (\(selectedCount))")
                    .font(NebliiTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? NebliiColor.primaryInk : NebliiColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(NebliiColor.oledElevated, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                dismiss()
            } label: {
                Text("I'm done reviewing")
                    .font(NebliiTypography.chipLabel)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: NebliiSpacing.md) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 42))
                .foregroundStyle(NebliiColor.warmCream)
            Text("Nothing left to reschedule")
                .font(NebliiTypography.sectionHeading)
                .foregroundStyle(NebliiColor.primaryInk)
            Text("All tasks for this day are already complete.")
                .font(NebliiTypography.bodyRegular)
                .foregroundStyle(NebliiColor.secondaryInk)
            Spacer()
            Button { dismiss() } label: {
                Text("I'm done reviewing")
                    .font(NebliiTypography.ctaLabel)
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(NebliiColor.cosmicLatte, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.bottom, NebliiSpacing.md)
        }
    }

    private var moreOptionsSheet: some View {
        VStack(spacing: NebliiSpacing.md) {
            HStack {
                Text("Choose destination")
                    .font(NebliiTypography.modalNavTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                Button { isShowingMoreOptions = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.top, NebliiSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                    DatePicker("Target date", selection: $customTargetDate, displayedComponents: [.date])
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(NebliiColor.warmCream)
                        .padding(NebliiSpacing.xs)
                        .background(
                            NebliiColor.oledSurface,
                            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                        )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: NebliiSpacing.xs) {
                            ForEach(TimeOfDaySection.allCases) { section in
                                let isChosen = customTargetSection == section
                                Button { customTargetSection = section } label: {
                                    Text(section.menuTitle)
                                        .font(NebliiTypography.chipLabel)
                                        .foregroundStyle(
                                            isChosen ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk
                                        )
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(
                                            isChosen ? NebliiColor.cosmicLatte : NebliiColor.oledElevated,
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
                            .font(NebliiTypography.ctaLabel)
                            .foregroundStyle(NebliiColor.cosmicLatteInk)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(NebliiColor.cosmicLatte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.lg)
            }
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
    }

    private func toggleSelection(for id: UUID) {
        if selectedTaskIDs.contains(id) {
            selectedTaskIDs.remove(id)
        } else {
            selectedTaskIDs.insert(id)
        }
    }
}

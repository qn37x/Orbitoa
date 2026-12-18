import SwiftUI

/// Interactive remaining-tasks rescheduler sheet for moving incomplete tasks to tomorrow or another date.
public struct RemainingTasksSheetView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTaskIDs: Set<UUID>
    @State private var isShowingMoreOptions = false
    @State private var customTargetDate: Date
    @State private var customTargetSection: TimeOfDaySection = .morning

    public let tasks: [OrbitoaTask]
    public let referenceDate: Date
    public let calendar: Calendar
    public let onMoveTasksToDate: ([OrbitoaTask], Date, TimeOfDaySection?) -> Void

    public init(
        tasks: [OrbitoaTask],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        onMoveTasksToDate: @escaping ([OrbitoaTask], Date, TimeOfDaySection?) -> Void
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

    private var selectedTasks: [OrbitoaTask] {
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
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.top, OrbitoaSpacing.md)
                .padding(.bottom, OrbitoaSpacing.xs)

            if tasks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
                        Text(selectionHeadline)
                            .font(OrbitoaTypography.sectionHeading)
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .padding(.bottom, OrbitoaSpacing.xxs)

                        ForEach(tasks) { task in
                            selectableTaskRow(for: task)
                        }
                    }
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.top, OrbitoaSpacing.xs)
                    .padding(.bottom, OrbitoaSpacing.lg)
                }

                footerActions
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.top, OrbitoaSpacing.xs)
                    .padding(.bottom, OrbitoaSpacing.md)
            }
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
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
                .font(OrbitoaTypography.displayTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 38, height: 38)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close remaining tasks")
        }
    }

    private func selectableTaskRow(for task: OrbitoaTask) -> some View {
        let isSelected = selectedTaskIDs.contains(task.id)
        return Button {
            toggleSelection(for: task.id)
        } label: {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text("\(task.section.menuTitle) • \(task.formattedDuration)")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                Image(systemName: isSelected ? "checkmark" : "")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(isSelected ? OrbitoaColor.cosmicLatte : Color.clear)
                    )
                    .overlay(
                        Circle().strokeBorder(
                            isSelected ? OrbitoaColor.cosmicLatte : OrbitoaColor.tertiaryInk,
                            lineWidth: 1.6
                        )
                    )
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, 14)
            .background(
                OrbitoaColor.oledSurface,
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.cosmicLatte.opacity(0.45) : OrbitoaColor.hairlineBorder,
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
        VStack(spacing: OrbitoaSpacing.xs) {
            Button {
                onMoveTasksToDate(selectedTasks, tomorrowDate, nil)
                dismiss()
            } label: {
                Text("Move to tomorrow (\(selectedCount))")
                    .font(OrbitoaTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? OrbitoaColor.cosmicLatteInk : OrbitoaColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(
                        selectedCount > 0 ? OrbitoaColor.cosmicLatte : OrbitoaColor.oledElevated,
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                isShowingMoreOptions = true
            } label: {
                Text("More options to move (\(selectedCount))")
                    .font(OrbitoaTypography.ctaLabel)
                    .foregroundStyle(selectedCount > 0 ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(OrbitoaColor.oledElevated, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)

            Button {
                dismiss()
            } label: {
                Text("I'm done reviewing")
                    .font(OrbitoaTypography.chipLabel)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyState: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 42))
                .foregroundStyle(OrbitoaColor.cosmicLatte)
            Text("Nothing left to reschedule")
                .font(OrbitoaTypography.sectionHeading)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text("All tasks for this day are already complete.")
                .font(OrbitoaTypography.bodyRegular)
                .foregroundStyle(OrbitoaColor.secondaryInk)
            Spacer()
            Button { dismiss() } label: {
                Text("I'm done reviewing")
                    .font(OrbitoaTypography.ctaLabel)
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(OrbitoaColor.cosmicLatte, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.bottom, OrbitoaSpacing.md)
        }
    }

    private var moreOptionsSheet: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            HStack {
                Text("Choose destination")
                    .font(OrbitoaTypography.modalNavTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Spacer()
                Button { isShowingMoreOptions = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(width: 34, height: 34)
                        .orbitoaGlassCircle(isInteractive: true)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.top, OrbitoaSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                    DatePicker("Target date", selection: $customTargetDate, displayedComponents: [.date])
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                        .tint(OrbitoaColor.cosmicLatte)
                        .padding(OrbitoaSpacing.xs)
                        .background(
                            OrbitoaColor.oledSurface,
                            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                        )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: OrbitoaSpacing.xs) {
                            ForEach(TimeOfDaySection.allCases) { section in
                                let isChosen = customTargetSection == section
                                Button { customTargetSection = section } label: {
                                    Text(section.menuTitle)
                                        .font(OrbitoaTypography.chipLabel)
                                        .foregroundStyle(
                                            isChosen ? OrbitoaColor.cosmicLatteInk : OrbitoaColor.primaryInk
                                        )
                                        .padding(.horizontal, 14)
                                        .frame(height: 36)
                                        .background(
                                            isChosen ? OrbitoaColor.cosmicLatte : OrbitoaColor.oledElevated,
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
                            .font(OrbitoaTypography.ctaLabel)
                            .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(OrbitoaColor.cosmicLatte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.bottom, OrbitoaSpacing.lg)
            }
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func toggleSelection(for id: UUID) {
        if selectedTaskIDs.contains(id) {
            selectedTaskIDs.remove(id)
        } else {
            selectedTaskIDs.insert(id)
        }
    }
}

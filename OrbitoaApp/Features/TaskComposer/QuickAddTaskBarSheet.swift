import SwiftData
import SwiftUI

/// Draft payload handed off when promoting Quick-Add into the full `TaskComposerView`.
public struct QuickAddDraftPayload: Identifiable, Sendable {
    public let id = UUID()
    public let title: String
    public let section: TimeOfDaySection
    public let date: Date
    public let repeatRule: TaskRepeatRule

    public init(
        title: String,
        section: TimeOfDaySection,
        date: Date,
        repeatRule: TaskRepeatRule = .none
    ) {
        self.title = title
        self.section = section
        self.date = date
        self.repeatRule = repeatRule
    }
}

/// Compact keyboard-attached inline quick-add bar for creating Today tasks or promoting to full composer.
public struct QuickAddTaskBarSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @FocusState private var isTitleFocused: Bool

    @State private var viewModel: TaskComposerViewModel

    public let selectedDate: Date
    public let onTaskCreated: (OrbitoaTask) -> Void
    public let onPromoteToComposer: (QuickAddDraftPayload) -> Void

    private static let repeatCycle: [TaskRepeatRule] = [.none, .daily, .weekdays, .weekly, .monthly]

    public init(
        defaultSection: TimeOfDaySection = .anytime,
        selectedDate: Date = Date(),
        onTaskCreated: @escaping (OrbitoaTask) -> Void = { _ in },
        onPromoteToComposer: @escaping (QuickAddDraftPayload) -> Void = { _ in }
    ) {
        self.selectedDate = selectedDate
        self.onTaskCreated = onTaskCreated
        self.onPromoteToComposer = onPromoteToComposer
        let model = TaskComposerViewModel(
            defaultSection: defaultSection,
            defaultDate: Calendar.current.startOfDay(for: selectedDate)
        )
        _viewModel = State(initialValue: model)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                TextField(
                    "",
                    text: $viewModel.title,
                    prompt: Text("Add a task...").foregroundStyle(OrbitoaColor.secondaryInk)
                )
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .tint(OrbitoaColor.cosmicLatte)
                .focused($isTitleFocused)
                .submitLabel(.done)
                .onSubmit(commitQuickTask)
                .accessibilityLabel("Quick task title")

                Button(action: commitQuickTask) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(
                            viewModel.canSave ? OrbitoaColor.cosmicLatteInk : OrbitoaColor.tertiaryInk
                        )
                        .frame(width: 38, height: 38)
                        .background(
                            Circle().fill(
                                viewModel.canSave ? OrbitoaColor.cosmicLatte : OrbitoaColor.oledElevated
                            )
                        )
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canSave)
                .accessibilityLabel("Save quick task")
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                Button(action: cycleSection) {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.section.systemImage)
                            .font(.system(size: 11, weight: .bold))
                        Text(viewModel.section.calendarDisplayTitle)
                            .font(OrbitoaTypography.microLabel)
                            .tracking(0.6)
                    }
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(OrbitoaColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Time of day: \(viewModel.section.menuTitle)")

                Button(action: cycleRepeat) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.2.squarepath")
                            .font(.system(size: 11, weight: .bold))
                        Text(viewModel.repeatRule.quickAddLabel)
                            .font(OrbitoaTypography.microLabel)
                            .tracking(0.6)
                    }
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(OrbitoaColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Repeat: \(viewModel.repeatRule.displayName)")

                Button(action: toggleVoiceCapture) {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.voiceState == .listening ? "waveform" : "mic.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(viewModel.voiceState == .listening ? "Listening" : "Speak")
                            .font(OrbitoaTypography.chipLabel)
                    }
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(OrbitoaColor.cosmicLatte, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Speak to add task")

                Spacer(minLength: OrbitoaSpacing.xxs)

                Button(action: promoteToFullComposer) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(width: 36, height: 36)
                        .orbitoaGlassCircle(isInteractive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open full Add task composer")
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, OrbitoaSpacing.md)
        .background(OrbitoaColor.oledSurface.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { isTitleFocused = true }
        .onDisappear { viewModel.cancelVoiceCapture() }
    }

    private func cycleSection() {
        let all = TimeOfDaySection.allCases
        guard let currentIndex = all.firstIndex(of: viewModel.section) else { return }
        viewModel.section = all[(currentIndex + 1) % all.count]
    }

    private func cycleRepeat() {
        let cycle = Self.repeatCycle
        guard let currentIndex = cycle.firstIndex(of: viewModel.repeatRule) else {
            viewModel.repeatRule = .none
            return
        }
        viewModel.repeatRule = cycle[(currentIndex + 1) % cycle.count]
    }

    private func toggleVoiceCapture() {
        if viewModel.voiceState == .listening {
            viewModel.cancelVoiceCapture()
        } else {
            viewModel.beginVoiceCapture()
        }
    }

    private func promoteToFullComposer() {
        viewModel.cancelVoiceCapture()
        let payload = QuickAddDraftPayload(
            title: viewModel.title,
            section: viewModel.section,
            date: selectedDate,
            repeatRule: viewModel.repeatRule
        )
        dismiss()
        onPromoteToComposer(payload)
    }

    private func commitQuickTask() {
        guard viewModel.canSave else { return }
        viewModel.applyInferredVisualStyle()
        if let saved = try? viewModel.saveTask(in: modelContext) {
            onTaskCreated(saved)
            dismiss()
        }
    }
}

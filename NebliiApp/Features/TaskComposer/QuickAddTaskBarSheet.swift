import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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

/// Inline iOS 26 Liquid Glass quick-add bar docked directly above the keyboard for Today tasks.
public struct QuickAddTaskBarSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @FocusState private var isTitleFocused: Bool

    @State private var viewModel: TaskComposerViewModel
    @State private var hasReceivedFocus = false
    @State private var isTransitioningToSheet = false

    public let selectedDate: Date
    public let onTaskCreated: (NebliiTask) -> Void
    public let onPromoteToComposer: (QuickAddDraftPayload) -> Void
    public let onDismiss: (() -> Void)?

    private static let repeatCycle: [TaskRepeatRule] = [.none, .daily, .weekdays, .weekly, .monthly]

    public init(
        defaultSection: TimeOfDaySection = .anytime,
        selectedDate: Date = Date(),
        onTaskCreated: @escaping (NebliiTask) -> Void = { _ in },
        onPromoteToComposer: @escaping (QuickAddDraftPayload) -> Void = { _ in },
        onDismiss: (() -> Void)? = nil
    ) {
        self.selectedDate = selectedDate
        self.onTaskCreated = onTaskCreated
        self.onPromoteToComposer = onPromoteToComposer
        self.onDismiss = onDismiss
        let model = TaskComposerViewModel(
            defaultSection: defaultSection,
            defaultDate: Calendar.current.startOfDay(for: selectedDate)
        )
        _viewModel = State(initialValue: model)
    }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            inputHeaderRow
            controlsRow
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.top, NebliiSpacing.md)
        .padding(.bottom, NebliiSpacing.sm)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : .clear,
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .padding(.horizontal, NebliiSpacing.xs)
        .padding(.bottom, NebliiSpacing.xs)
        .onAppear {
            isTransitioningToSheet = false
            isTitleFocused = true
        }
        .onDisappear { viewModel.cancelVoiceCapture() }
        .onChange(of: isTitleFocused) { _, focused in
            if focused {
                hasReceivedFocus = true
            } else if hasReceivedFocus && viewModel.voiceState != .listening && !isTransitioningToSheet {
                closeBar()
            }
        }

        #if canImport(UIKit)
        content.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            if hasReceivedFocus && viewModel.voiceState != .listening && !isTransitioningToSheet {
                closeBar()
            }
        }
        #else
        content
        #endif
    }
}

private extension QuickAddTaskBarSheet {
    var inputHeaderRow: some View {
        HStack(alignment: .top, spacing: NebliiSpacing.xs) {
            TextField(
                "",
                text: $viewModel.title,
                prompt: Text(viewModel.voiceState == .listening ? "Listening…" : "Add a task...")
                    .foregroundStyle(NebliiColor.secondaryInk),
                axis: .vertical
            )
            .font(.system(size: 20, weight: .regular))
            .foregroundStyle(NebliiColor.primaryInk)
            .tint(NebliiColor.warmCream)
            .lineLimit(1...3)
            .focused($isTitleFocused)
            .submitLabel(.done)
            .onSubmit {
                if viewModel.canSave {
                    commitQuickTask()
                } else {
                    closeBar()
                }
            }
            .accessibilityLabel("Quick task title")

            Button {
                isTitleFocused = false
                closeBar()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .frame(width: 28, height: 28)
                    .background(NebliiColor.oledElevated, in: Circle())
                    .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close quick add")
        }
    }

    var controlsRow: some View {
        HStack(spacing: NebliiSpacing.xs) {
            Button(action: cycleSection) {
                HStack(spacing: 5) {
                    Image(systemName: viewModel.section.systemImage)
                        .font(.system(size: 11, weight: .bold))
                    Text(viewModel.section.calendarDisplayTitle)
                        .font(NebliiTypography.microLabel)
                        .tracking(0.6)
                }
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(NebliiColor.oledElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Time of day: \(viewModel.section.menuTitle)")

            Button(action: cycleRepeat) {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.2.squarepath")
                        .font(.system(size: 11, weight: .bold))
                    Text(viewModel.repeatRule.quickAddLabel)
                        .font(NebliiTypography.microLabel)
                        .tracking(0.6)
                }
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(NebliiColor.oledElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Repeat: \(viewModel.repeatRule.displayName)")

            Button(action: promoteToFullComposer) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 36, height: 36)
                    .background(NebliiColor.oledElevated, in: Circle())
                    .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open full Add task composer")

            Spacer(minLength: NebliiSpacing.xs)

            primaryActionButton
        }
    }

    var primaryActionButton: some View {
        let isListening = viewModel.voiceState == .listening
        return Button {
            if viewModel.canSave {
                commitQuickTask()
            } else {
                toggleVoiceCapture()
            }
        } label: {
            Image(systemName: viewModel.canSave ? "checkmark" : (isListening ? "stop.fill" : "waveform"))
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(NebliiColor.invertedInk)
                .frame(width: 40, height: 40)
                .background(
                    isListening ? NebliiColor.destructive : NebliiColor.warmCream,
                    in: Circle()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            viewModel.canSave ? "Save quick task" : (isListening ? "Stop voice input" : "Speak to add task")
        )
    }

    func cycleSection() {
        let all = TimeOfDaySection.allCases
        guard let currentIndex = all.firstIndex(of: viewModel.section) else { return }
        viewModel.section = all[(currentIndex + 1) % all.count]
    }

    func cycleRepeat() {
        let cycle = Self.repeatCycle
        guard let currentIndex = cycle.firstIndex(of: viewModel.repeatRule) else {
            viewModel.repeatRule = .none
            return
        }
        viewModel.repeatRule = cycle[(currentIndex + 1) % cycle.count]
    }

    func toggleVoiceCapture() {
        if viewModel.voiceState == .listening {
            viewModel.cancelVoiceCapture()
        } else {
            viewModel.beginVoiceCapture()
        }
    }

    func promoteToFullComposer() {
        isTransitioningToSheet = true
        isTitleFocused = false
        viewModel.cancelVoiceCapture()
        let payload = QuickAddDraftPayload(
            title: viewModel.title,
            section: viewModel.section,
            date: selectedDate,
            repeatRule: viewModel.repeatRule
        )
        closeBar()
        onPromoteToComposer(payload)
    }

    func commitQuickTask() {
        guard viewModel.canSave else {
            NebliiHaptics.error()
            return
        }
        viewModel.applyInferredVisualStyle()
        do {
            let saved = try viewModel.saveTask(in: modelContext)
            NebliiHaptics.success()
            onTaskCreated(saved)
            closeBar()
        } catch {
            NebliiLog.error(category: "QuickAddTaskBarSheet", "Failed saving quick task: \(error.localizedDescription)")
            NebliiHaptics.error()
        }
    }

    func closeBar() {
        viewModel.cancelVoiceCapture()
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }
}

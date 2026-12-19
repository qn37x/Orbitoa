import SwiftUI

/// Voice capture CTA card with pulsing waveform respecting `accessibilityReduceMotion`.
struct TaskComposerVoiceCaptureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimatingWave = false

    let voiceState: TaskVoiceCaptureState
    let onTapCapture: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Button(action: onTapCapture) {
                    HStack(spacing: OrbitoaSpacing.sm) {
                        Image(systemName: isListening ? "waveform.circle.fill" : "mic.fill")
                            .font(.system(.title3, weight: .semibold))
                            .foregroundStyle(isListening ? OrbitoaColor.invertedInk : OrbitoaColor.periwinkleAccent)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isListening ? "Listening for your task…" : "Speak your task")
                                .font(OrbitoaTypography.cardTitle)
                                .foregroundStyle(isListening ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)

                            Text("Try \"Do laundry for 45m in the evening\"")
                                .font(OrbitoaTypography.caption)
                                .foregroundStyle(
                                    isListening
                                        ? OrbitoaColor.invertedInk.opacity(0.85)
                                        : OrbitoaColor.secondaryInk
                                )
                                .lineLimit(2)
                        }

                        Spacer(minLength: OrbitoaSpacing.xs)

                        if isListening {
                            TaskComposerWaveformBars(isAnimating: !reduceMotion && isAnimatingWave)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.vertical, OrbitoaSpacing.sm)
                    .frame(minHeight: 54)
                    .background(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                            .fill(isListening ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isListening)
                .accessibilityLabel(isListening ? "Listening for task voice capture" : "Speak your task")
                .accessibilityHint("Captures your voice to fill task title, duration, and time of day")
            }

            voiceStatusBanner
        }
        .onAppear {
            updateWaveAnimation(listening: isListening)
        }
        .onDisappear {
            isAnimatingWave = false
        }
        .onChange(of: isListening) { _, listening in
            updateWaveAnimation(listening: listening)
        }
        .onChange(of: reduceMotion) { _, _ in
            updateWaveAnimation(listening: isListening)
        }
    }

    private var isListening: Bool {
        voiceState == .listening
    }

    private func updateWaveAnimation(listening: Bool) {
        guard listening, !reduceMotion else {
            isAnimatingWave = false
            return
        }
        isAnimatingWave = false
        withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
            isAnimatingWave = true
        }
    }

    @ViewBuilder
    private var voiceStatusBanner: some View {
        switch voiceState {
        case .idle, .listening:
            EmptyView()
        case .finished(let transcript):
            Label("Heard: \"\(transcript)\"", systemImage: "checkmark.circle.fill")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.success)
                .fixedSize(horizontal: false, vertical: true)
        case .denied:
            Label(
                "Microphone or Speech access is off. Enable permissions in Settings to dictate tasks.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(OrbitoaTypography.caption)
            .foregroundStyle(OrbitoaColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.destructive)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct TaskComposerWaveformBars: View {
    let isAnimating: Bool
    private let baseHeights: [CGFloat] = [10, 20, 14, 24, 12]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(baseHeights.enumerated()), id: \.offset) { index, baseHeight in
                let activeHeight = index.isMultiple(of: 2) ? baseHeight * 0.55 : baseHeight * 1.15
                Capsule()
                    .fill(OrbitoaColor.invertedInk)
                    .frame(width: 4, height: isAnimating ? activeHeight : baseHeight)
            }
        }
        .frame(height: 26)
        .accessibilityHidden(true)
    }
}

/// Emoji and pastel badge color picker card.
struct TaskComposerStylePickerCard: View {
    @Binding var selectedEmoji: String
    @Binding var selectedColor: OrbitoaBadgeColor
    let onAutoMatchStyle: () -> Void

    private let curatedEmojis: [String] = [
        "✅", "🧺", "💳", "🧠", "☀️", "🥗",
        "📚", "🛒", "🏃", "📞", "🌙", "🎨"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("ICON & COLOR")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Spacer()

                Button("Match title", action: onAutoMatchStyle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Match icon and color to title")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(curatedEmojis, id: \.self) { emoji in
                        let isSelected = selectedEmoji == emoji
                        Button {
                            selectedEmoji = emoji
                        } label: {
                            Text(emoji)
                                .font(.title2)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                                .background(
                                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                                        .fill(isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.canvas)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                                            lineWidth: isSelected ? 2 : 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Emoji \(emoji)")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(OrbitoaBadgeColor.allCases) { color in
                        let isSelected = selectedColor == color
                        Button {
                            selectedColor = color
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(color.fillColor)
                                    .frame(width: 34, height: 34)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.divider,
                                                lineWidth: isSelected ? 2.5 : 1
                                            )
                                    )

                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(.caption2, weight: .bold))
                                        .foregroundStyle(color.foregroundColor)
                                }
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(color.displayName) badge color")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }
}

/// Duration presets, time-of-day section pills, and optional start-time picker.
struct TaskComposerScheduleCard: View {
    @Binding var durationMinutes: Int
    @Binding var section: TimeOfDaySection
    @Binding var includeStartTime: Bool
    @Binding var scheduledDate: Date
    @Binding var startTime: Date

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            durationSection
            sectionSelector
            startTimeSection
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("DURATION")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(TaskComposerViewModel.durationPresets, id: \.self) { minutes in
                        let isSelected = durationMinutes == minutes
                        let label = TaskComposerViewModel.presetLabel(for: minutes)
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text(label)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                                .padding(.horizontal, OrbitoaSpacing.md)
                                .frame(minWidth: 52, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.lavenderSurface)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(minutes) minutes")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var sectionSelector: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("TIME OF DAY")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    ForEach(TimeOfDaySection.allCases) { item in
                        let isSelected = section == item
                        Button {
                            section = item
                        } label: {
                            HStack(spacing: OrbitoaSpacing.xxs) {
                                Image(systemName: item.systemImage)
                                    .font(.system(.caption, weight: .semibold))
                                    .accessibilityHidden(true)

                                Text(item.displayTitle)
                                    .font(OrbitoaTypography.sectionPill)
                            }
                            .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                            .padding(.horizontal, OrbitoaSpacing.sm)
                            .frame(minHeight: 44)
                            .background(
                                Capsule()
                                    .fill(isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.displayTitle)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var startTimeSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Toggle(isOn: $includeStartTime) {
                Label("Set specific start time", systemImage: "clock")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }
            .tint(OrbitoaColor.periwinkleAccent)
            .frame(minHeight: 44)

            if includeStartTime {
                HStack(spacing: OrbitoaSpacing.sm) {
                    DatePicker(
                        "Date",
                        selection: $scheduledDate,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .accessibilityLabel("Scheduled date")

                    DatePicker(
                        "Start time",
                        selection: $startTime,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .accessibilityLabel("Start time")
                }
            }
        }
    }
}

import SwiftUI

/// Voice capture CTA card with pulsing waveform respecting `accessibilityReduceMotion`.
struct TaskComposerVoiceCaptureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimatingWave = false

    let voiceState: TaskVoiceCaptureState
    let onTapCapture: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.sm) {
                Button(action: onTapCapture) {
                    HStack(spacing: TiimoSpacing.sm) {
                        Image(systemName: isListening ? "waveform.circle.fill" : "mic.fill")
                            .font(.system(.title3, weight: .semibold))
                            .foregroundStyle(isListening ? TiimoColor.invertedInk : TiimoColor.periwinkleAccent)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isListening ? "Listening for your task…" : "Speak your task")
                                .font(TiimoTypography.cardTitle)
                                .foregroundStyle(isListening ? TiimoColor.invertedInk : TiimoColor.primaryInk)

                            Text("Try \"Do laundry for 45m in the evening\"")
                                .font(TiimoTypography.caption)
                                .foregroundStyle(
                                    isListening
                                        ? TiimoColor.invertedInk.opacity(0.85)
                                        : TiimoColor.secondaryInk
                                )
                                .lineLimit(2)
                        }

                        Spacer(minLength: TiimoSpacing.xs)

                        if isListening {
                            TaskComposerWaveformBars(isAnimating: !reduceMotion && isAnimatingWave)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(TiimoColor.periwinkleAccent)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, TiimoSpacing.md)
                    .padding(.vertical, TiimoSpacing.sm)
                    .frame(minHeight: 54)
                    .background(
                        RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
                            .fill(isListening ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface)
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
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.success)
                .fixedSize(horizontal: false, vertical: true)
        case .denied:
            Label(
                "Microphone or Speech access is off. Enable permissions in Settings to dictate tasks.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(TiimoTypography.caption)
            .foregroundStyle(TiimoColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.destructive)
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
                    .fill(TiimoColor.invertedInk)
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
    @Binding var selectedColor: TiimoBadgeColor
    let onAutoMatchStyle: () -> Void

    private let curatedEmojis: [String] = [
        "✅", "🧺", "💳", "🧠", "☀️", "🥗",
        "📚", "🛒", "🏃", "📞", "🌙", "🎨"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("ICON & COLOR")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Spacer()

                Button("Match title", action: onAutoMatchStyle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Match icon and color to title")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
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
                                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                                        .fill(isSelected ? TiimoColor.lavenderSurface : TiimoColor.canvas)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TiimoBadgeColor.allCases) { color in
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
                                                isSelected ? TiimoColor.primaryInk : TiimoColor.divider,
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
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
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
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            durationSection
            sectionSelector
            startTimeSection
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("DURATION")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TaskComposerViewModel.durationPresets, id: \.self) { minutes in
                        let isSelected = durationMinutes == minutes
                        let label = TaskComposerViewModel.presetLabel(for: minutes)
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text(label)
                                .font(TiimoTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                                .padding(.horizontal, TiimoSpacing.md)
                                .frame(minWidth: 52, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? TiimoColor.primaryInk : TiimoColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("TIME OF DAY")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TimeOfDaySection.allCases) { item in
                        let isSelected = section == item
                        Button {
                            section = item
                        } label: {
                            HStack(spacing: TiimoSpacing.xxs) {
                                Image(systemName: item.systemImage)
                                    .font(.system(.caption, weight: .semibold))
                                    .accessibilityHidden(true)

                                Text(item.displayTitle)
                                    .font(TiimoTypography.sectionPill)
                            }
                            .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                            .padding(.horizontal, TiimoSpacing.sm)
                            .frame(minHeight: 44)
                            .background(
                                Capsule()
                                    .fill(isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Toggle(isOn: $includeStartTime) {
                Label("Set specific start time", systemImage: "clock")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.primaryInk)
            }
            .tint(TiimoColor.periwinkleAccent)
            .frame(minHeight: 44)

            if includeStartTime {
                HStack(spacing: TiimoSpacing.sm) {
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
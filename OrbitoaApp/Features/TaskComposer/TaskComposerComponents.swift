import SwiftUI

/// Voice capture CTA card with pulsing waveform respecting `accessibilityReduceMotion`.
struct TaskComposerVoiceCaptureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimatingWave = false

    let voiceState: TaskVoiceCaptureState
    let onTapCapture: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.sm) {
                Button(action: onTapCapture) {
                    HStack(spacing: YolloaSpacing.sm) {
                        Image(systemName: isListening ? "waveform.circle.fill" : "mic.fill")
                            .font(.system(.title3, weight: .semibold))
                            .foregroundStyle(isListening ? YolloaColor.invertedInk : YolloaColor.periwinkleAccent)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isListening ? "Listening for your task…" : "Speak your task")
                                .font(YolloaTypography.cardTitle)
                                .foregroundStyle(isListening ? YolloaColor.invertedInk : YolloaColor.primaryInk)

                            Text("Try \"Do laundry for 45m in the evening\"")
                                .font(YolloaTypography.caption)
                                .foregroundStyle(
                                    isListening
                                        ? YolloaColor.invertedInk.opacity(0.85)
                                        : YolloaColor.secondaryInk
                                )
                                .lineLimit(2)
                        }

                        Spacer(minLength: YolloaSpacing.xs)

                        if isListening {
                            TaskComposerWaveformBars(isAnimating: !reduceMotion && isAnimatingWave)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(YolloaColor.periwinkleAccent)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, YolloaSpacing.md)
                    .padding(.vertical, YolloaSpacing.sm)
                    .frame(minHeight: 54)
                    .background(
                        RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
                            .fill(isListening ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface)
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
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.success)
                .fixedSize(horizontal: false, vertical: true)
        case .denied:
            Label(
                "Microphone or Speech access is off. Enable permissions in Settings to dictate tasks.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(YolloaTypography.caption)
            .foregroundStyle(YolloaColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.destructive)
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
                    .fill(YolloaColor.invertedInk)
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
    @Binding var selectedColor: YolloaBadgeColor
    let onAutoMatchStyle: () -> Void

    private let curatedEmojis: [String] = [
        "✅", "🧺", "💳", "🧠", "☀️", "🥗",
        "📚", "🛒", "🏃", "📞", "🌙", "🎨"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("ICON & COLOR")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

                Spacer()

                Button("Match title", action: onAutoMatchStyle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Match icon and color to title")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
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
                                    RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                                        .fill(isSelected ? YolloaColor.lavenderSurface : YolloaColor.canvas)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(YolloaBadgeColor.allCases) { color in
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
                                                isSelected ? YolloaColor.primaryInk : YolloaColor.divider,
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
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            durationSection
            sectionSelector
            startTimeSection
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("DURATION")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(TaskComposerViewModel.durationPresets, id: \.self) { minutes in
                        let isSelected = durationMinutes == minutes
                        let label = TaskComposerViewModel.presetLabel(for: minutes)
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text(label)
                                .font(YolloaTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                                .padding(.horizontal, YolloaSpacing.md)
                                .frame(minWidth: 52, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? YolloaColor.primaryInk : YolloaColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("TIME OF DAY")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(TimeOfDaySection.allCases) { item in
                        let isSelected = section == item
                        Button {
                            section = item
                        } label: {
                            HStack(spacing: YolloaSpacing.xxs) {
                                Image(systemName: item.systemImage)
                                    .font(.system(.caption, weight: .semibold))
                                    .accessibilityHidden(true)

                                Text(item.displayTitle)
                                    .font(YolloaTypography.sectionPill)
                            }
                            .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                            .padding(.horizontal, YolloaSpacing.sm)
                            .frame(minHeight: 44)
                            .background(
                                Capsule()
                                    .fill(isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Toggle(isOn: $includeStartTime) {
                Label("Set specific start time", systemImage: "clock")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.primaryInk)
            }
            .tint(YolloaColor.periwinkleAccent)
            .frame(minHeight: 44)

            if includeStartTime {
                HStack(spacing: YolloaSpacing.sm) {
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

import SwiftUI

/// Voice capture CTA card with pulsing waveform respecting `accessibilityReduceMotion`.
struct TaskComposerVoiceCaptureCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimatingWave = false

    let voiceState: TaskVoiceCaptureState
    let onTapCapture: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                Button(action: onTapCapture) {
                    HStack(spacing: NebliiSpacing.sm) {
                        Image(systemName: isListening ? "waveform.circle.fill" : "mic.fill")
                            .font(.system(.title3, weight: .semibold))
                            .foregroundStyle(isListening ? NebliiColor.invertedInk : NebliiColor.periwinkleAccent)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isListening ? "Listening for your task…" : "Speak your task")
                                .font(NebliiTypography.cardTitle)
                                .foregroundStyle(isListening ? NebliiColor.invertedInk : NebliiColor.primaryInk)

                            Text("Try \"Do laundry for 45m in the evening\"")
                                .font(NebliiTypography.caption)
                                .foregroundStyle(
                                    isListening
                                        ? NebliiColor.invertedInk.opacity(0.85)
                                        : NebliiColor.secondaryInk
                                )
                                .lineLimit(2)
                        }

                        Spacer(minLength: NebliiSpacing.xs)

                        if isListening {
                            TaskComposerWaveformBars(isAnimating: !reduceMotion && isAnimatingWave)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(NebliiColor.periwinkleAccent)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.vertical, NebliiSpacing.sm)
                    .frame(minHeight: 54)
                    .background(
                        RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                            .fill(isListening ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface)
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
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.success)
                .fixedSize(horizontal: false, vertical: true)
        case .denied:
            Label(
                "Microphone or Speech access is off. Enable permissions in Settings to dictate tasks.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(NebliiTypography.caption)
            .foregroundStyle(NebliiColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.circle.fill")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.destructive)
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
                    .fill(NebliiColor.invertedInk)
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
    @Binding var selectedColor: NebliiBadgeColor
    let onAutoMatchStyle: () -> Void

    private let curatedEmojis: [String] = [
        "✅", "🧺", "💳", "🧠", "☀️", "🥗",
        "📚", "🛒", "🏃", "📞", "🌙", "🎨"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text("ICON & COLOR")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)

                Spacer()

                Button("Match title", action: onAutoMatchStyle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.periwinkleAccent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Match icon and color to title")
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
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
                                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                                        .fill(isSelected ? NebliiColor.lavenderSurface : NebliiColor.canvas)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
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
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(NebliiBadgeColor.allCases) { color in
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
                                                isSelected ? NebliiColor.primaryInk : NebliiColor.divider,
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
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            durationSection
            sectionSelector
            startTimeSection
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("DURATION")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(TaskComposerViewModel.durationPresets, id: \.self) { minutes in
                        let isSelected = durationMinutes == minutes
                        let label = TaskComposerViewModel.presetLabel(for: minutes)
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text(label)
                                .font(NebliiTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                                .padding(.horizontal, NebliiSpacing.md)
                                .frame(minWidth: 52, minHeight: 44)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? NebliiColor.primaryInk : NebliiColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("TIME OF DAY")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(TimeOfDaySection.allCases) { item in
                        let isSelected = section == item
                        Button {
                            section = item
                        } label: {
                            HStack(spacing: NebliiSpacing.xxs) {
                                Image(systemName: item.systemImage)
                                    .font(.system(.caption, weight: .semibold))
                                    .accessibilityHidden(true)

                                Text(item.displayTitle)
                                    .font(NebliiTypography.sectionPill)
                            }
                            .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                            .padding(.horizontal, NebliiSpacing.sm)
                            .frame(minHeight: 44)
                            .background(
                                Capsule()
                                    .fill(isSelected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Toggle(isOn: $includeStartTime) {
                Label("Set specific start time", systemImage: "clock")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.primaryInk)
            }
            .tint(NebliiColor.periwinkleAccent)
            .frame(minHeight: 44)

            if includeStartTime {
                HStack(spacing: NebliiSpacing.sm) {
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

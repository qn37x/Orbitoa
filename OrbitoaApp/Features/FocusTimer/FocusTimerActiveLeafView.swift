import SwiftUI

/// Active and paused Focus timer leaf rendering the progress ring, Outfit countdown, and centered controls.
struct FocusTimerActiveLeafView: View {
    let viewModel: FocusTimerViewModel
    let onComplete: () -> Void

    private static let sideSlotWidth: CGFloat = 88

    private var isRunning: Bool {
        viewModel.state.phase == .running
    }

    var body: some View {
        VStack(spacing: OrbitoaSpacing.lg) {
            FocusRingView(
                progress: viewModel.state.progress,
                emoji: viewModel.state.taskEmoji,
                badgeColor: viewModel.state.badgeColor,
                isRunning: isRunning
            )

            VStack(spacing: OrbitoaSpacing.md) {
                Text(viewModel.state.formattedCountdown)
                    .font(OrbitoaTypography.outfit(size: 52, weight: .regular, relativeTo: .largeTitle).monospacedDigit())
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                    .contentTransition(.numericText(countsDown: true))
                    .accessibilityLabel("Remaining time \(viewModel.state.formattedCountdown)")

                primaryControlsRow

                secondaryPausedActions
                    .opacity(isRunning ? 0 : 1)
                    .allowsHitTesting(!isRunning)
                    .accessibilityHidden(isRunning)
            }
            .frame(height: 184, alignment: .top)
        }
    }

    private var primaryControlsRow: some View {
        HStack(spacing: OrbitoaSpacing.md) {
            Group {
                if isRunning {
                    Button {
                        viewModel.adjustTime(minutes: 1)
                    } label: {
                        Text("+ 1 min")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .opacity(viewModel.canIncreaseTime ? 1.0 : 0.35)
                    .disabled(!viewModel.canIncreaseTime)
                    .accessibilityLabel("Add 1 minute to focus session")
                } else {
                    Text("Paused")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(minHeight: 44)
                }
            }
            .frame(width: Self.sideSlotWidth, alignment: .trailing)

            Button {
                viewModel.togglePlayPause()
            } label: {
                Image(systemName: isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .frame(width: 108, height: 52)
                    .background(OrbitoaColor.cosmicLatte, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isRunning ? "Pause focus" : "Resume focus")

            Color.clear
                .frame(width: Self.sideSlotWidth, height: 44)
                .accessibilityHidden(true)
        }
    }

    private var secondaryPausedActions: some View {
        HStack(spacing: OrbitoaSpacing.xl) {
            Button {
                viewModel.reset()
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onComplete) {
                Label("Finish", systemImage: "checkmark.circle")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview("Active — Running") {
    let runningState = FocusTimerState(
        taskTitle: "Focus",
        taskEmoji: "⏳",
        badgeColor: .cream,
        totalSeconds: 900,
        remainingSeconds: 892,
        elapsedSeconds: 8,
        phase: .running
    )
    ZStack {
        OrbitoaColor.canvas.ignoresSafeArea()
        FocusTimerActiveLeafView(
            viewModel: FocusTimerViewModel(initialState: runningState),
            onComplete: {}
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Active — Paused") {
    let pausedState = FocusTimerState(
        taskTitle: "Focus",
        taskEmoji: "⏳",
        badgeColor: .cream,
        totalSeconds: 900,
        remainingSeconds: 761,
        elapsedSeconds: 139,
        phase: .paused
    )
    ZStack {
        OrbitoaColor.canvas.ignoresSafeArea()
        FocusTimerActiveLeafView(
            viewModel: FocusTimerViewModel(initialState: pausedState),
            onComplete: {}
        )
    }
    .preferredColorScheme(.dark)
}

#if canImport(ActivityKit)
import ActivityKit
#endif
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(ActivityKit) && canImport(WidgetKit)
/// Live Activity configuration for Tiimo's Focus Timer on Lock Screen and Dynamic Island.
struct TiimoFocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TiimoFocusActivityAttributes.self) { context in
            TiimoFocusLockScreenView(
                attributes: context.attributes,
                state: context.state
            )
            .activityBackgroundTint(TiimoWidgetPalette.canvasDark)
            .activitySystemActionForegroundColor(TiimoWidgetPalette.periwinkleSoft)
            .widgetURL(URL(string: "tiimo://focus"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.taskEmoji)
                        .font(.title2)
                        .frame(width: 36, height: 36)
                        .background(
                            TiimoWidgetPalette.color(hex: context.attributes.badgeColorHex),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        TiimoFocusCountdownLabel(state: context.state)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(TiimoWidgetPalette.periwinkleSoft)
                        Text(context.state.isRunning ? "Focusing" : "Paused")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.taskTitle)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        HStack {
                            Label(context.state.soundscapeName, systemImage: "headphones")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int((context.state.progressFraction * 100).rounded()))%")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(TiimoWidgetPalette.periwinkleSoft)
                        }
                        ProgressView(value: context.state.progressFraction)
                            .tint(TiimoWidgetPalette.periwinkle)
                    }
                }
            } compactLeading: {
                Text(context.attributes.taskEmoji)
                    .font(.caption)
            } compactTrailing: {
                Text(context.state.formattedRemaining)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(TiimoWidgetPalette.periwinkleSoft)
            } minimal: {
                Text(context.attributes.taskEmoji)
                    .font(.caption2)
            }
            .widgetURL(URL(string: "tiimo://focus"))
            .keylineTint(TiimoWidgetPalette.periwinkle)
        }
    }
}

/// Lock Screen and StandBy banner view for an active Tiimo Focus session.
struct TiimoFocusLockScreenView: View {
    let attributes: TiimoFocusActivityAttributes
    let state: TiimoFocusActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(attributes.taskEmoji)
                    .font(.title3)
                    .frame(width: 38, height: 38)
                    .background(
                        TiimoWidgetPalette.color(hex: attributes.badgeColorHex),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(attributes.taskTitle)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(state.soundscapeName) • \(state.isRunning ? "Focusing" : "Paused")")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.76))
                }

                Spacer(minLength: 8)

                TiimoFocusCountdownLabel(state: state)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(TiimoWidgetPalette.periwinkleSoft)
            }

            ProgressView(value: state.progressFraction)
                .tint(TiimoWidgetPalette.periwinkle)
        }
        .padding(16)
    }
}

/// Shared countdown text capturing a single `Date()` instance to guarantee a valid `ClosedRange`.
private struct TiimoFocusCountdownLabel: View {
    let state: TiimoFocusActivityAttributes.ContentState

    var body: some View {
        let now = Date()
        if state.isRunning, let endDate = state.targetEndDate, endDate > now {
            Text(timerInterval: now...endDate, countsDown: true)
        } else {
            Text(state.formattedRemaining)
        }
    }
}
#endif

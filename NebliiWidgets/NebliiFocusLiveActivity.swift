#if canImport(ActivityKit)
import ActivityKit
#endif
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(ActivityKit) && canImport(WidgetKit)
/// Live Activity configuration for Neblii's Focus Timer on Lock Screen and Dynamic Island.
struct NebliiFocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NebliiFocusActivityAttributes.self) { context in
            NebliiFocusLockScreenView(
                attributes: context.attributes,
                state: context.state
            )
            .activityBackgroundTint(NebliiWidgetPalette.canvasDark)
            .activitySystemActionForegroundColor(NebliiWidgetPalette.cosmicLatte)
            .widgetURL(URL(string: "neblii://focus"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.taskEmoji)
                        .font(.title2)
                        .frame(width: 36, height: 36)
                        .background(
                            NebliiWidgetPalette.color(hex: context.attributes.badgeColorHex),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        NebliiFocusCountdownLabel(state: context.state)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(NebliiWidgetPalette.cosmicLatte)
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
                                .foregroundStyle(NebliiWidgetPalette.cosmicLatte)
                        }
                        ProgressView(value: context.state.progressFraction)
                            .tint(NebliiWidgetPalette.cosmicLatte)
                    }
                }
            } compactLeading: {
                Text(context.attributes.taskEmoji)
                    .font(.caption)
            } compactTrailing: {
                Text(context.state.formattedRemaining)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(NebliiWidgetPalette.cosmicLatte)
            } minimal: {
                Text(context.attributes.taskEmoji)
                    .font(.caption2)
            }
            .widgetURL(URL(string: "neblii://focus"))
            .keylineTint(NebliiWidgetPalette.cosmicLatte)
        }
    }
}

/// Lock Screen and StandBy banner view for an active Neblii Focus session.
struct NebliiFocusLockScreenView: View {
    let attributes: NebliiFocusActivityAttributes
    let state: NebliiFocusActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(attributes.taskEmoji)
                    .font(.title3)
                    .frame(width: 38, height: 38)
                    .background(
                        NebliiWidgetPalette.color(hex: attributes.badgeColorHex),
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

                NebliiFocusCountdownLabel(state: state)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(NebliiWidgetPalette.cosmicLatte)
            }

            ProgressView(value: state.progressFraction)
                .tint(NebliiWidgetPalette.cosmicLatte)
        }
        .padding(16)
    }
}

/// Shared countdown text capturing a single `Date()` instance to guarantee a valid `ClosedRange`.
private struct NebliiFocusCountdownLabel: View {
    let state: NebliiFocusActivityAttributes.ContentState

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

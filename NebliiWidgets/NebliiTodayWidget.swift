#if canImport(AppIntents)
import AppIntents
#endif
import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

#if canImport(WidgetKit)
/// Timeline snapshot rendered by `NebliiTodayWidget`.
struct NebliiTodayEntry: TimelineEntry, Sendable {
    let date: Date
    let tasks: [NebliiWidgetTaskItem]
    let focus: NebliiWidgetFocusItem?
    let isPlaceholder: Bool
    let isSharedSyncAvailable: Bool

    var completedCount: Int {
        tasks.filter(\.isCompleted).count
    }

    var totalCount: Int {
        tasks.count
    }

    var progressFraction: Double {
        guard !tasks.isEmpty else {
            return 0.0
        }
        return Double(completedCount) / Double(tasks.count)
    }

    var nextIncompleteTask: NebliiWidgetTaskItem? {
        tasks.first(where: { !$0.isCompleted })
    }
}

/// Timeline provider reading App Group task and focus snapshots for Neblii widgets.
struct NebliiTodayTimelineProvider: TimelineProvider {
    private let store = NebliiWidgetStore()

    func placeholder(in context: Context) -> NebliiTodayEntry {
        NebliiTodayEntry(
            date: Date(),
            tasks: NebliiWidgetStore.sampleTasks,
            focus: nil,
            isPlaceholder: true,
            isSharedSyncAvailable: true
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (NebliiTodayEntry) -> Void) {
        let tasks = store.loadTasks()
        let entry = NebliiTodayEntry(
            date: Date(),
            tasks: tasks.isEmpty ? NebliiWidgetStore.sampleTasks : tasks,
            focus: store.loadFocus(),
            isPlaceholder: tasks.isEmpty,
            isSharedSyncAvailable: store.isSharedContainerAvailable
        )
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NebliiTodayEntry>) -> Void) {
        let now = Date()
        let tasks = store.loadTasks()
        let entry = NebliiTodayEntry(
            date: now,
            tasks: tasks,
            focus: store.loadFocus(),
            isPlaceholder: false,
            isSharedSyncAvailable: store.isSharedContainerAvailable
        )
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now)
            ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

/// Multi-family SwiftUI view for Today's Plan Home Screen & Lock Screen widgets.
struct NebliiTodayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let entry: NebliiTodayEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                widgetBackground
            }
            .widgetURL(URL(string: "neblii://today"))
    }

    @ViewBuilder
    private var content: some View {
        if !entry.isPlaceholder && !entry.isSharedSyncAvailable {
            VStack(alignment: .leading, spacing: 6) {
                Text("Open Neblii")
                    .font(.headline)
                    .foregroundStyle(NebliiWidgetPalette.primaryInk)
                Text("Widget sync needs App Groups.")
                    .font(.caption)
                    .foregroundStyle(NebliiWidgetPalette.secondaryInk)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            familyContent
        }
    }

    @ViewBuilder
    private var familyContent: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        case .accessoryCircular:
            accessoryCircularView
        case .accessoryRectangular:
            accessoryRectangularView
        default:
            smallView
        }
    }

    @ViewBuilder
    private var widgetBackground: some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular:
            Color.clear
        default:
            if reduceTransparency {
                NebliiWidgetPalette.systemBackground
            } else {
                LinearGradient(
                    colors: [
                        NebliiWidgetPalette.systemBackground,
                        NebliiWidgetPalette.surfacePill.opacity(0.45)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(entry.completedCount)/\(entry.totalCount)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NebliiWidgetPalette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(NebliiWidgetPalette.surfacePill, in: Capsule())
            }

            if let task = entry.nextIncompleteTask ?? entry.tasks.first {
                interactiveSmallTaskRow(task)
            } else {
                Text("Plan your first block in Neblii")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
            ProgressView(value: entry.progressFraction)
                .tint(NebliiWidgetPalette.accent)
        }
    }

    @ViewBuilder
    private func interactiveSmallTaskRow(_ task: NebliiWidgetTaskItem) -> some View {
        #if canImport(AppIntents)
        Button(intent: ToggleWidgetTaskIntent(taskIDString: task.id.uuidString)) {
            smallTaskLabel(task)
        }
        .buttonStyle(.plain)
        #else
        smallTaskLabel(task)
        #endif
    }

    private func smallTaskLabel(_ task: NebliiWidgetTaskItem) -> some View {
        HStack(spacing: 8) {
            Text(task.emoji)
                .font(.title3)
                .frame(width: 32, height: 32)
                .background(
                    NebliiWidgetPalette.color(hex: task.badgeColorHex),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)
                Text("\(task.durationMinutes)m")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TODAY")
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(NebliiWidgetPalette.accent)

                Text("\(entry.completedCount)/\(entry.totalCount) done")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer(minLength: 0)

                if let focus = entry.focus {
                    HStack(spacing: 4) {
                        Text(focus.taskEmoji)
                            .font(.caption2)
                        Text(NebliiFocusActivityFormatter.formattedRemaining(seconds: focus.remainingSeconds))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(NebliiWidgetPalette.surfacePill, in: Capsule())
                } else {
                    ProgressView(value: entry.progressFraction)
                        .tint(NebliiWidgetPalette.accent)
                }
            }
            .frame(maxWidth: 108, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                if entry.tasks.isEmpty {
                    Text("No tasks synced yet.\nTap to plan in Neblii.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.tasks.prefix(3)) { task in
                        interactiveMediumTaskRow(task)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func interactiveMediumTaskRow(_ task: NebliiWidgetTaskItem) -> some View {
        #if canImport(AppIntents)
        Button(intent: ToggleWidgetTaskIntent(taskIDString: task.id.uuidString)) {
            mediumTaskLabel(task)
        }
        .buttonStyle(.plain)
        #else
        mediumTaskLabel(task)
        #endif
    }

    private func mediumTaskLabel(_ task: NebliiWidgetTaskItem) -> some View {
        HStack(spacing: 8) {
            Text(task.emoji)
                .font(.subheadline)
            Text(task.title)
                .font(.caption.weight(.medium))
                .foregroundStyle(task.isCompleted ? .secondary : .primary)
                .strikethrough(task.isCompleted)
                .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.subheadline)
                .foregroundStyle(
                    task.isCompleted ? NebliiWidgetPalette.success : NebliiWidgetPalette.accent
                )
        }
        .frame(minHeight: 28)
    }

    private var accessoryCircularView: some View {
        Gauge(value: entry.progressFraction) {
            Text("Neblii")
        } currentValueLabel: {
            Text("\(entry.completedCount)/\(entry.totalCount)")
                .font(.caption2.weight(.bold))
        }
        .gaugeStyle(.accessoryCircular)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("NEBLII TODAY")
                .font(.caption2.weight(.bold))
                .widgetAccentable()

            if let task = entry.nextIncompleteTask ?? entry.tasks.first {
                Text("\(task.emoji) \(task.title)")
                    .font(.headline)
                    .lineLimit(1)
                Text("\(entry.completedCount)/\(entry.totalCount) complete • \(task.durationMinutes)m")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("All clear for now")
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Interactive Home Screen and Lock Screen widget displaying Today's Neblii plan.
struct NebliiTodayWidget: Widget {
    static let kind = "com.neblii.app.widgets.today"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: NebliiTodayTimelineProvider()) { entry in
            NebliiTodayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Today's Plan")
        .description("See your upcoming tasks and check them off right from your Home or Lock Screen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}
#endif

import SwiftUI

/// Compact bottom sheet shown when tapping a task in To-do or Calendar/Today for quick actions.
public struct TaskQuickActionSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    public let task: NebliiTask
    public let lists: [TaskList]
    public let onEdit: () -> Void
    public let onMoveToList: (UUID?) -> Void
    public let onStartTask: () -> Void
    public let onSkipTask: () -> Void
    public let onSchedule: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: NebliiSpacing.sm),
        GridItem(.flexible(), spacing: NebliiSpacing.sm)
    ]

    public init(
        task: NebliiTask,
        lists: [TaskList],
        onEdit: @escaping () -> Void,
        onMoveToList: @escaping (UUID?) -> Void,
        onStartTask: @escaping () -> Void,
        onSkipTask: @escaping () -> Void,
        onSchedule: @escaping () -> Void
    ) {
        self.task = task
        self.lists = lists
        self.onEdit = onEdit
        self.onMoveToList = onMoveToList
        self.onStartTask = onStartTask
        self.onSkipTask = onSkipTask
        self.onSchedule = onSchedule
    }

    private var durationDescription: String {
        let minutes = max(1, task.durationMinutes)
        return minutes == 1 ? "Takes about 1 minute" : "Takes about \(minutes) minutes"
    }

    private var resolvedListName: String {
        if let listID = task.listID,
           let matched = lists.first(where: { $0.id == listID }) {
            return matched.name
        }
        return "To-do"
    }

    public var body: some View {
        ZStack(alignment: .top) {
            sheetBackground
                .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: NebliiSpacing.lg) {
                    topBar

                    heroSection

                    metadataCard

                    actionGrid
                }
                .padding(.horizontal, NebliiSpacing.lg)
                .padding(.top, NebliiSpacing.xl)
                .padding(.bottom, NebliiSpacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents([.height(560), .large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(32)
    }

    private var sheetBackground: some View {
        ZStack {
            NebliiColor.canvas.ignoresSafeArea()
            if !reduceTransparency {
                LinearGradient(
                    colors: [
                        task.badgeColor.fillColor.opacity(0.28),
                        task.badgeColor.fillColor.opacity(0.08),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
        }
    }

    private var topBar: some View {
        GlassEffectContainer(spacing: NebliiSpacing.sm) {
            HStack {
                Button {
                    onEdit()
                    dismiss()
                } label: {
                    Text("Edit")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .contentShape(Capsule())
                        .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Capsule())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit task")

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                        .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss task sheet")
            }
        }
    }

    private var heroSection: some View {
        VStack(spacing: NebliiSpacing.md) {
            Circle()
                .fill(task.badgeColor.fillColor)
                .frame(width: 112, height: 112)
                .overlay {
                    Text(task.emoji)
                        .font(.system(size: 50))
                        .accessibilityHidden(true)
                }

            Text(task.title)
                .font(NebliiTypography.outfit(size: 30, weight: .medium, relativeTo: .title))
                .foregroundStyle(NebliiColor.primaryInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(.top, NebliiSpacing.xxs)
    }

    private var metadataCard: some View {
        VStack(spacing: 0) {
            metadataRow(systemImage: "clock", text: durationDescription)

            Divider()
                .overlay(NebliiColor.divider)
                .padding(.horizontal, NebliiSpacing.md)

            metadataRow(systemImage: "tray", text: "In \(resolvedListName)")
        }
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
        )
    }

    private func metadataRow(systemImage: String, text: String) -> some View {
        HStack(spacing: NebliiSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(NebliiColor.secondaryInk)
                .frame(width: 20)

            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()
        }
        .padding(.horizontal, NebliiSpacing.md)
        .frame(minHeight: 48)
    }

    private var actionGrid: some View {
        LazyVGrid(columns: columns, spacing: NebliiSpacing.sm) {
            moveToListButton

            actionPillButton(title: "Start task", systemImage: "play.circle") {
                onStartTask()
                dismiss()
            }

            actionPillButton(title: "Skip task", systemImage: "xmark.circle") {
                onSkipTask()
                dismiss()
            }

            actionPillButton(title: "Schedule", systemImage: "calendar") {
                onSchedule()
                dismiss()
            }
        }
    }

    private var moveToListButton: some View {
        Menu {
            Button {
                onMoveToList(nil)
            } label: {
                if task.listID == nil {
                    Label("To-do", systemImage: "checkmark")
                } else {
                    Text("To-do")
                }
            }

            ForEach(lists) { list in
                Button {
                    onMoveToList(list.id)
                } label: {
                    if task.listID == list.id {
                        Label(list.name, systemImage: "checkmark")
                    } else {
                        Text(list.name)
                    }
                }
            }
        } label: {
            actionPillLabel(title: "Move to list", systemImage: "tray")
        }
        .accessibilityLabel("Move to list")
    }

    private func actionPillButton(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            actionPillLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func actionPillLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(NebliiColor.primaryInk)
        .frame(maxWidth: .infinity, minHeight: 54)
        .padding(.horizontal, NebliiSpacing.sm)
        .background(NebliiColor.oledSurface, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
        )
    }
}

#Preview("Task Quick Action Sheet") {
    let sampleTask = NebliiTask(
        title: "Organize the desk surface",
        emoji: "🖥️",
        badgeColor: .sky,
        durationMinutes: 15
    )
    Color.black
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            TaskQuickActionSheet(
                task: sampleTask,
                lists: [],
                onEdit: {},
                onMoveToList: { _ in },
                onStartTask: {},
                onSkipTask: {},
                onSchedule: {}
            )
        }
        .preferredColorScheme(.dark)
}

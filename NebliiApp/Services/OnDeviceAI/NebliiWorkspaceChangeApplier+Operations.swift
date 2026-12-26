import Foundation
import SwiftData

extension NebliiWorkspaceChangeApplier {
    static func execute(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        switch operation.kind {
        case .createList: applyCreateList(operation, ctx: &ctx)
        case .updateList: applyUpdateList(operation, ctx: &ctx)
        case .deleteList: applyDeleteList(operation, ctx: &ctx)
        case .createTask: applyCreateTask(operation, ctx: &ctx)
        case .updateTask: applyUpdateTask(operation, ctx: &ctx)
        case .moveTask: applyMoveTask(operation, ctx: &ctx)
        case .addSubtasks: applyAddSubtasks(operation, ctx: &ctx)
        case .completeTask, .reopenTask: applyToggleComplete(operation, ctx: &ctx)
        case .mergeTasks: applyMergeTasks(operation, ctx: &ctx)
        case .deleteTask: applyDeleteTask(operation, ctx: &ctx)
        case .reorderTasks: applyReorderTasks(operation, ctx: &ctx)
        case .convertToRoutine: applyConvertToRoutine(operation, ctx: &ctx)
        }
    }

    private static func recordTask(_ task: NebliiTask, deleted: Bool = false, in state: inout ApplyState) {
        if let existing = state.taskSnapshots[task.id] {
            if deleted && !existing.wasDeleted {
                state.taskSnapshots[task.id] = makeTaskUndoRecord(task, wasDeleted: true)
            }
            return
        }
        state.taskSnapshots[task.id] = makeTaskUndoRecord(task, wasDeleted: deleted)
    }

    private static func makeTaskUndoRecord(_ task: NebliiTask, wasDeleted: Bool) -> NebliiTaskUndoRecord {
        NebliiTaskUndoRecord(
            id: task.id, title: task.title, emoji: task.emoji, badgeColorRaw: task.badgeColorRaw,
            durationMinutes: task.durationMinutes, sectionRaw: task.sectionRaw, priorityRaw: task.priorityRaw,
            listID: task.listID, categoryName: task.categoryName, scheduledDate: task.scheduledDate,
            startTime: task.startTime, sortOrder: task.sortOrder, isCompleted: task.isCompleted,
            completedAt: task.completedAt,
            subtaskTitles: task.subtasks.sorted { $0.sortOrder < $1.sortOrder }.map { ($0.title, $0.isCompleted) },
            wasDeleted: wasDeleted
        )
    }

    private static func recordList(_ list: TaskList, deleted: Bool = false, in state: inout ApplyState) {
        guard state.listSnapshots[list.id] == nil else { return }
        state.listSnapshots[list.id] = NebliiListUndoRecord(
            id: list.id, name: list.name, details: list.details, emoji: list.emoji,
            badgeColorRaw: list.badgeColorRaw, category: list.category, sortOrder: list.sortOrder,
            isPinned: list.isPinned, wasDeleted: deleted
        )
    }

    private static func resolvedListID(for operation: NebliiWorkspaceChangeItem, tempListIDs: [String: UUID]) -> UUID? {
        if let raw = operation.targetListRef?.trimmingCharacters(in: .whitespacesAndNewlines),
           raw.lowercased() == "inbox" || raw.lowercased() == "none" {
            return nil
        }
        if let explicit = operation.resolvedTargetListID { return explicit }
        if let ref = operation.targetListRef, let mapped = tempListIDs[ref] { return mapped }
        return nil
    }

    private static func applyCreateList(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let name = operation.title, !name.isEmpty else { return }
        let color = operation.colorHex.map { NebliiBadgeColorMapper.nearestBadgeColor(forHex: $0) } ?? .cream
        let nextOrder = (ctx.listByID.values.map(\.sortOrder).max() ?? -1) + 1
        let list = TaskList(
            name: name, details: operation.details ?? "",
            emoji: (operation.emoji?.isEmpty == false ? operation.emoji : nil) ?? "📋",
            badgeColor: color, category: operation.category ?? "General",
            sortOrder: nextOrder, isPinned: operation.isPinned ?? false
        )
        ctx.modelContext.insert(list)
        ctx.listByID[list.id] = list
        if let tempRef = operation.tempListRef, !tempRef.isEmpty { ctx.tempListIDs[tempRef] = list.id }
        ctx.state.createdListIDs.append(list.id)
        ctx.state.appliedCount += 1
    }

    private static func applyUpdateList(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let list = ctx.listByID[id] else { return }
        recordList(list, in: &ctx.state)
        if let name = operation.title, !name.isEmpty { list.name = name }
        if let emoji = operation.emoji, !emoji.isEmpty { list.emoji = emoji }
        if let details = operation.details { list.details = details }
        if let category = operation.category, !category.isEmpty { list.category = category }
        if let hex = operation.colorHex, !hex.isEmpty {
            list.badgeColor = NebliiBadgeColorMapper.nearestBadgeColor(forHex: hex)
        }
        if let pinned = operation.isPinned { list.isPinned = pinned }
        ctx.state.appliedCount += 1
    }

    private static func applyDeleteList(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let list = ctx.listByID[id] else { return }
        recordList(list, deleted: true, in: &ctx.state)
        let fallbackListID = resolvedListID(for: operation, tempListIDs: ctx.tempListIDs)
        for task in ctx.taskByID.values where task.listID == id {
            recordTask(task, in: &ctx.state)
            task.listID = fallbackListID
        }
        ctx.modelContext.delete(list)
        ctx.listByID.removeValue(forKey: id)
        ctx.state.appliedCount += 1
    }

    private static func applyCreateTask(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let title = operation.title, !title.isEmpty else { return }
        let startTime = NebliiBadgeColorMapper.parseISO8601Date(operation.scheduledStartISO, calendar: ctx.calendar)
        let section = operation.sectionRaw.flatMap(TimeOfDaySection.init(rawValue:))
            ?? startTime.map { TimeOfDaySection.section(forHour: ctx.calendar.component(.hour, from: $0)) }
            ?? .anytime
        let color = operation.colorHex.map { NebliiBadgeColorMapper.nearestBadgeColor(forHex: $0) } ?? .cream
        let priority = operation.priorityRaw.flatMap(TaskPriority.init(rawValue:)) ?? .medium
        let task = NebliiTask(
            title: title, emoji: (operation.emoji?.isEmpty == false ? operation.emoji : nil) ?? "✅",
            badgeColor: color, section: section, priority: priority,
            scheduledDate: startTime.map { ctx.calendar.startOfDay(for: $0) },
            startTime: startTime, durationMinutes: operation.durationMinutes ?? 30,
            sortOrder: (ctx.taskByID.values.map(\.sortOrder).max() ?? -1) + 1,
            listID: resolvedListID(for: operation, tempListIDs: ctx.tempListIDs),
            categoryName: operation.category
        )
        ctx.modelContext.insert(task)
        for (idx, step) in operation.subtasks.enumerated() {
            let sub = SubTask(title: step, sortOrder: idx, parentTask: task)
            ctx.modelContext.insert(sub)
            task.subtasks.append(sub)
        }
        ctx.taskByID[task.id] = task
        ctx.state.createdTaskIDs.append(task.id)
        ctx.state.appliedCount += 1
    }

    private static func applyUpdateTask(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let task = ctx.taskByID[id] else { return }
        recordTask(task, in: &ctx.state)
        if let title = operation.title, !title.isEmpty { task.title = title }
        if let emoji = operation.emoji, !emoji.isEmpty { task.emoji = emoji }
        if let hex = operation.colorHex, !hex.isEmpty {
            task.badgeColor = NebliiBadgeColorMapper.nearestBadgeColor(forHex: hex)
        }
        if let mins = operation.durationMinutes { task.durationMinutes = mins }
        if let prio = operation.priorityRaw.flatMap(TaskPriority.init(rawValue:)) { task.priority = prio }
        if let cat = operation.category { task.categoryName = cat.isEmpty ? nil : cat }
        if let parsedStart = NebliiBadgeColorMapper.parseISO8601Date(operation.scheduledStartISO, calendar: ctx.calendar) {
            let sec = operation.sectionRaw.flatMap(TimeOfDaySection.init(rawValue:))
                ?? TimeOfDaySection.section(forHour: ctx.calendar.component(.hour, from: parsedStart))
            task.reschedule(to: ctx.calendar.startOfDay(for: parsedStart), startTime: parsedStart, section: sec)
        } else if let sec = operation.sectionRaw.flatMap(TimeOfDaySection.init(rawValue:)) {
            task.section = sec
        }
        ctx.state.appliedCount += 1
    }

    private static func applyMoveTask(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let task = ctx.taskByID[id] else { return }
        recordTask(task, in: &ctx.state)
        task.listID = resolvedListID(for: operation, tempListIDs: ctx.tempListIDs)
        ctx.state.appliedCount += 1
    }

    private static func applyAddSubtasks(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let task = ctx.taskByID[id], !operation.subtasks.isEmpty else { return }
        recordTask(task, in: &ctx.state)
        let baseOrder = (task.subtasks.map(\.sortOrder).max() ?? -1) + 1
        for (offset, step) in operation.subtasks.enumerated() {
            let sub = SubTask(title: step, sortOrder: baseOrder + offset, parentTask: task)
            ctx.modelContext.insert(sub)
            task.subtasks.append(sub)
        }
        ctx.state.appliedCount += 1
    }

    private static func applyToggleComplete(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let task = ctx.taskByID[id] else { return }
        recordTask(task, in: &ctx.state)
        let shouldComplete = operation.kind == .completeTask
        if task.isCompleted != shouldComplete { task.toggleCompleted() }
        ctx.state.appliedCount += 1
    }

    private static func applyMergeTasks(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let primaryID = operation.resolvedTargetID, let primary = ctx.taskByID[primaryID] else { return }
        let duplicates = operation.resolvedSecondaryIDs.filter { $0 != primaryID }.compactMap { ctx.taskByID[$0] }
        guard !duplicates.isEmpty else { return }
        recordTask(primary, in: &ctx.state)
        if let title = operation.title, !title.isEmpty { primary.title = title }
        var nextOrder = (primary.subtasks.map(\.sortOrder).max() ?? -1) + 1
        for dup in duplicates {
            recordTask(dup, deleted: true, in: &ctx.state)
            let steps = dup.subtasks.isEmpty ? [dup.title] : dup.subtasks.map(\.title)
            for step in steps {
                let sub = SubTask(title: step, sortOrder: nextOrder, parentTask: primary)
                ctx.modelContext.insert(sub)
                primary.subtasks.append(sub)
                nextOrder += 1
            }
            ctx.modelContext.delete(dup)
            ctx.taskByID.removeValue(forKey: dup.id)
        }
        ctx.state.appliedCount += 1
    }

    private static func applyDeleteTask(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        guard let id = operation.resolvedTargetID, let task = ctx.taskByID[id] else { return }
        recordTask(task, deleted: true, in: &ctx.state)
        ctx.modelContext.delete(task)
        ctx.taskByID.removeValue(forKey: id)
        ctx.state.appliedCount += 1
    }

    private static func applyReorderTasks(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        let ids = operation.resolvedSecondaryIDs
        guard !ids.isEmpty else { return }
        for (index, id) in ids.enumerated() {
            guard let task = ctx.taskByID[id] else { continue }
            recordTask(task, in: &ctx.state)
            task.sortOrder = index
        }
        ctx.state.appliedCount += 1
    }

    private static func applyConvertToRoutine(_ operation: NebliiWorkspaceChangeItem, ctx: inout ApplyContext) {
        let sourceTask = operation.resolvedTargetID.flatMap { ctx.taskByID[$0] }
        let title = (operation.title?.isEmpty == false ? operation.title : nil) ?? sourceTask?.title ?? ""
        guard !title.isEmpty else { return }
        let emoji = (operation.emoji?.isEmpty == false ? operation.emoji : nil) ?? sourceTask?.emoji ?? "✨"
        let routine = RoutineTemplate(
            title: title, summary: operation.details ?? "Created by Neblii AI",
            emoji: emoji, badgeColor: sourceTask?.badgeColor ?? .cream,
            section: sourceTask?.section ?? .morning
        )
        ctx.modelContext.insert(routine)
        let steps = !operation.subtasks.isEmpty ? operation.subtasks : (sourceTask?.subtasks.map(\.title) ?? [title])
        for (idx, stepTitle) in steps.enumerated() {
            let step = RoutineStep(title: stepTitle, durationMinutes: 10, sortOrder: idx, routine: routine)
            ctx.modelContext.insert(step)
            routine.steps.append(step)
        }
        ctx.state.createdRoutineIDs.append(routine.id)
        ctx.state.appliedCount += 1
    }
}

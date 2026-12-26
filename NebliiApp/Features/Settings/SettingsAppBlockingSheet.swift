import SwiftData
import SwiftUI
#if canImport(FamilyControls)
import FamilyControls
#endif

/// Neblii-styled sheet for enabling App Blocking, picking blocked apps, and tuning the daily task unlock limit.
public struct SettingsAppBlockingSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Query private var tasks: [NebliiTask]

    @Bindable private var store: AppBlockingStore
    @State private var selectedCategory: BlockableAppCategory?
    @State private var customAppName = ""
    #if canImport(FamilyControls)
    @State private var isShowingFamilyPicker = false
    #endif

    public init(store: AppBlockingStore = .shared) {
        self.store = store
    }

    private var completedTodayCount: Int {
        AppBlockingEngine.completedTasksToday(from: tasks)
    }

    private var config: AppBlockingConfiguration {
        store.configuration
    }

    private var filteredApps: [BlockableAppItem] {
        let all = store.allAvailableApps
        guard let selectedCategory else { return all }
        return all.filter { $0.category == selectedCategory }
    }

    public var body: some View {
        VStack(spacing: 0) {
            sheetHeaderBar

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    unlockProgressCard
                    blockingToggleCard
                    taskThresholdCard
                    blockedAppsSection
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.sm)
                .padding(.bottom, NebliiSpacing.xl)
            }
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .onAppear {
            store.syncUnlockStatus(completedTodayCount: completedTodayCount)
        }
        .onChange(of: completedTodayCount) { _, newValue in
            store.syncUnlockStatus(completedTodayCount: newValue)
        }
        #if canImport(FamilyControls)
        .familyActivityPicker(isPresented: $isShowingFamilyPicker, selection: $store.familyActivitySelection)
        #endif
    }
}

private extension SettingsAppBlockingSheet {
    var sheetHeaderBar: some View {
        GlassEffectContainer(spacing: NebliiSpacing.sm) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 40, height: 40)
                        .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close app blocking")

                Spacer()

                Text("App blocking")
                    .font(NebliiTypography.modalNavTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Spacer()

                Button {
                    NebliiHaptics.success()
                    dismiss()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(NebliiColor.cosmicLatteInk)
                        .frame(width: 40, height: 40)
                        .background(NebliiColor.cosmicLatte, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Done")
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, NebliiSpacing.sm)
        }
    }

    var unlockProgressCard: some View {
        let unlocked = config.isUnlocked(completedTasksToday: completedTodayCount)
        let remaining = config.remainingTasksToUnlock(completedTasksToday: completedTodayCount)
        let progress = config.unlockProgress(completedTasksToday: completedTodayCount)
        let statusTitle: String = {
            if !config.isEnabled { return "Blocking paused" }
            if config.blockedAppIDs.isEmpty { return "Choose apps to block" }
            return unlocked ? "Apps unlocked for today" : "Shield active"
        }()
        let statusSubtitle: String = {
            if !config.isEnabled {
                return "Turn on App Blocking to lock distracting apps until you finish today's goal."
            }
            if config.blockedAppIDs.isEmpty {
                return "Select at least one app below to activate your daily focus guard."
            }
            if unlocked {
                return "You completed \(completedTodayCount) of \(config.requiredTasksToUnlock) tasks today."
            }
            let word = remaining == 1 ? "task" : "tasks"
            return "Complete \(remaining) more \(word) today to unlock \(config.blockedAppIDs.count) blocked apps."
        }()
        let statusIcon = !config.isEnabled ? "shield.slash" : (unlocked ? "lock.open.fill" : "lock.shield.fill")
        let accent = unlocked ? NebliiColor.hex("#C9B28A") : NebliiColor.hex("#D97248")

        return VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                Image(systemName: statusIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? NebliiColor.cosmicLatte : NebliiColor.primaryInk)
                    .frame(width: 40, height: 40)
                    .background(accent.opacity(0.22), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text(statusSubtitle)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }

            if config.isEnabled && !config.blockedAppIDs.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(NebliiColor.divider)
                                .frame(height: 8)
                            Capsule()
                                .fill(unlocked ? NebliiColor.cosmicLatte : accent)
                                .frame(width: max(8, proxy.size.width * progress), height: 8)
                        }
                    }
                    .frame(height: 8)

                    HStack {
                        Text("\(completedTodayCount) / \(config.requiredTasksToUnlock) tasks today")
                            .font(NebliiTypography.microLabel)
                            .foregroundStyle(NebliiColor.secondaryInk)
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(NebliiTypography.microLabel)
                            .foregroundStyle(NebliiColor.primaryInk)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    var blockingToggleCard: some View {
        let enabledBinding = Binding<Bool>(
            get: { store.configuration.isEnabled },
            set: { newValue in
                store.configuration.isEnabled = newValue
                NebliiHaptics.selection()
            }
        )

        return SettingsSectionContainer(title: "Focus guard") {
            Toggle(isOn: enabledBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Block distracting apps")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text("Unlock automatically after completing daily tasks")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }
            .tint(NebliiColor.hex("#D97248"))
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, 14)
        }
    }

    var taskThresholdCard: some View {
        let current = config.requiredTasksToUnlock

        return SettingsSectionContainer(title: "Unlock threshold") {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tasks required to unlock")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(NebliiColor.primaryInk)
                        Text("Complete this many tasks today to lift the block")
                            .font(NebliiTypography.caption)
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }

                    Spacer(minLength: NebliiSpacing.sm)

                    HStack(spacing: NebliiSpacing.xs) {
                        thresholdStepButton(
                            symbol: "minus",
                            enabled: current > AppBlockingConfiguration.minRequiredTasks,
                            label: "Decrease required tasks"
                        ) {
                            store.setRequiredTasks(current - 1)
                        }

                        Text("\(current)")
                            .font(NebliiTypography.sectionHeading)
                            .foregroundStyle(NebliiColor.primaryInk)
                            .frame(minWidth: 28)

                        thresholdStepButton(
                            symbol: "plus",
                            enabled: current < AppBlockingConfiguration.maxRequiredTasks,
                            label: "Increase required tasks"
                        ) {
                            store.setRequiredTasks(current + 1)
                        }
                    }
                }

                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(AppBlockingEngine.quickTaskPresets, id: \.self) { preset in
                        let isSelected = current == preset
                        Button {
                            store.setRequiredTasks(preset)
                        } label: {
                            Text("\(preset) \(preset == 1 ? "task" : "tasks")")
                                .font(NebliiTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(
                                    isSelected ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk
                                )
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(
                                    isSelected ? NebliiColor.cosmicLatte : NebliiColor.canvas,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            isSelected ? Color.clear : NebliiColor.divider,
                                            lineWidth: 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(NebliiSpacing.md)
        }
    }

    func thresholdStepButton(
        symbol: String,
        enabled: Bool,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? NebliiColor.primaryInk : NebliiColor.tertiaryInk)
                .frame(width: 34, height: 34)
                .background(NebliiColor.canvas, in: Circle())
                .overlay(Circle().strokeBorder(NebliiColor.divider, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    var blockedAppsSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text("Blocked apps")
                    .font(NebliiTypography.outfit(size: 16, weight: .semibold, relativeTo: .headline))
                    .foregroundStyle(NebliiColor.secondaryInk)
                Spacer()
                Text("\(config.blockedAppIDs.count) selected")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
            .padding(.horizontal, NebliiSpacing.xxs)

            categoryFilterStrip
            customAppInputRow

            VStack(spacing: 0) {
                ForEach(Array(filteredApps.enumerated()), id: \.element.id) { index, app in
                    appSelectionRow(app)
                    if index < filteredApps.count - 1 {
                        SettingsRowDivider()
                    }
                }
            }
            .nebliiCardStyle()

            #if canImport(FamilyControls)
            screenTimeSyncFooter
            #endif
        }
    }

    var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                categoryChip(title: "All", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(BlockableAppCategory.allCases) { category in
                    categoryChip(title: category.displayName, isSelected: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
        }
    }

    func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(NebliiTypography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected ? NebliiColor.cosmicLatte : NebliiColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : NebliiColor.divider, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    var customAppInputRow: some View {
        HStack(spacing: NebliiSpacing.xs) {
            TextField("Add another app name...", text: $customAppName)
                .font(.system(size: 15))
                .foregroundStyle(NebliiColor.primaryInk)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onSubmit { addCustomAppIfValid() }

            Button {
                addCustomAppIfValid()
            } label: {
                Text("Add")
                    .font(NebliiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(NebliiColor.cosmicLatte, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(customAppName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 10)
        .nebliiCardStyle()
    }

    func appSelectionRow(_ app: BlockableAppItem) -> some View {
        let isBlocked = config.blockedAppIDs.contains(app.id)

        return Button {
            store.toggleApp(app.id)
        } label: {
            HStack(spacing: NebliiSpacing.sm) {
                Image(systemName: app.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isBlocked ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk)
                    .frame(width: 34, height: 34)
                    .background(
                        isBlocked ? NebliiColor.cosmicLatte : NebliiColor.canvas,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isBlocked ? Color.clear : NebliiColor.divider, lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text(app.category.displayName)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer(minLength: NebliiSpacing.xs)

                Image(systemName: isBlocked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isBlocked ? NebliiColor.hex("#D97248") : NebliiColor.tertiaryInk)
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(app.name), \(isBlocked ? "blocked" : "not blocked")")
    }

    #if canImport(FamilyControls)
    var screenTimeSyncFooter: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Button {
                Task {
                    await store.requestScreenTimeAuthorization()
                    if AuthorizationCenter.shared.authorizationStatus == .approved {
                        isShowingFamilyPicker = true
                    }
                }
            } label: {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Sync with iOS Screen Time")
                        .font(NebliiTypography.caption)
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.vertical, 12)
                .background(
                    NebliiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            if let note = store.screenTimeStatusNote {
                Text(note)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(.horizontal, NebliiSpacing.xxs)
            }
        }
        .padding(.top, NebliiSpacing.xs)
    }
    #endif

    func addCustomAppIfValid() {
        if store.addCustomApp(named: customAppName) {
            customAppName = ""
        }
    }
}

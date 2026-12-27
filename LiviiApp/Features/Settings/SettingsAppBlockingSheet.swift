import SwiftData
import SwiftUI
#if canImport(FamilyControls)
import FamilyControls
#endif

/// Livii-styled sheet for enabling App Blocking, picking blocked apps, and tuning the daily task unlock limit.
public struct SettingsAppBlockingSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Query private var tasks: [LiviiTask]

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
                VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                    unlockProgressCard
                    blockingToggleCard
                    taskThresholdCard
                    blockedAppsSection
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.sm)
                .padding(.bottom, LiviiSpacing.xl)
            }
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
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
        GlassEffectContainer(spacing: LiviiSpacing.sm) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(LiviiColor.primaryInk)
                        .frame(width: 40, height: 40)
                        .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close app blocking")

                Spacer()

                Text("App blocking")
                    .font(LiviiTypography.modalNavTitle)
                    .foregroundStyle(LiviiColor.primaryInk)

                Spacer()

                Button {
                    LiviiHaptics.success()
                    dismiss()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(LiviiColor.cosmicLatteInk)
                        .frame(width: 40, height: 40)
                        .background(LiviiColor.cosmicLatte, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Done")
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, LiviiSpacing.sm)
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
        let accent = unlocked ? LiviiColor.hex("#C9B28A") : LiviiColor.hex("#D97248")

        return VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.sm) {
                Image(systemName: statusIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? LiviiColor.cosmicLatte : LiviiColor.primaryInk)
                    .frame(width: 40, height: 40)
                    .background(accent.opacity(0.22), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text(statusSubtitle)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
            }

            if config.isEnabled && !config.blockedAppIDs.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(LiviiColor.divider)
                                .frame(height: 8)
                            Capsule()
                                .fill(unlocked ? LiviiColor.cosmicLatte : accent)
                                .frame(width: max(8, proxy.size.width * progress), height: 8)
                        }
                    }
                    .frame(height: 8)

                    HStack {
                        Text("\(completedTodayCount) / \(config.requiredTasksToUnlock) tasks today")
                            .font(LiviiTypography.microLabel)
                            .foregroundStyle(LiviiColor.secondaryInk)
                        Spacer()
                        Text("\(Int((progress * 100).rounded()))%")
                            .font(LiviiTypography.microLabel)
                            .foregroundStyle(LiviiColor.primaryInk)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    var blockingToggleCard: some View {
        let enabledBinding = Binding<Bool>(
            get: { store.configuration.isEnabled },
            set: { newValue in
                store.configuration.isEnabled = newValue
                LiviiHaptics.selection()
            }
        )

        return SettingsSectionContainer(title: "Focus guard") {
            Toggle(isOn: enabledBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Block distracting apps")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text("Unlock automatically after completing daily tasks")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
            }
            .tint(LiviiColor.hex("#D97248"))
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, 14)
        }
    }

    var taskThresholdCard: some View {
        let current = config.requiredTasksToUnlock

        return SettingsSectionContainer(title: "Unlock threshold") {
            VStack(alignment: .leading, spacing: LiviiSpacing.md) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tasks required to unlock")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(LiviiColor.primaryInk)
                        Text("Complete this many tasks today to lift the block")
                            .font(LiviiTypography.caption)
                            .foregroundStyle(LiviiColor.secondaryInk)
                    }

                    Spacer(minLength: LiviiSpacing.sm)

                    HStack(spacing: LiviiSpacing.xs) {
                        thresholdStepButton(
                            symbol: "minus",
                            enabled: current > AppBlockingConfiguration.minRequiredTasks,
                            label: "Decrease required tasks"
                        ) {
                            store.setRequiredTasks(current - 1)
                        }

                        Text("\(current)")
                            .font(LiviiTypography.sectionHeading)
                            .foregroundStyle(LiviiColor.primaryInk)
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

                HStack(spacing: LiviiSpacing.xs) {
                    ForEach(AppBlockingEngine.quickTaskPresets, id: \.self) { preset in
                        let isSelected = current == preset
                        Button {
                            store.setRequiredTasks(preset)
                        } label: {
                            Text("\(preset) \(preset == 1 ? "task" : "tasks")")
                                .font(LiviiTypography.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(
                                    isSelected ? LiviiColor.cosmicLatteInk : LiviiColor.primaryInk
                                )
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(
                                    isSelected ? LiviiColor.cosmicLatte : LiviiColor.canvas,
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            isSelected ? Color.clear : LiviiColor.divider,
                                            lineWidth: 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(LiviiSpacing.md)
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
                .foregroundStyle(enabled ? LiviiColor.primaryInk : LiviiColor.tertiaryInk)
                .frame(width: 34, height: 34)
                .background(LiviiColor.canvas, in: Circle())
                .overlay(Circle().strokeBorder(LiviiColor.divider, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    var blockedAppsSection: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack {
                Text("Blocked apps")
                    .font(LiviiTypography.outfit(size: 16, weight: .semibold, relativeTo: .headline))
                    .foregroundStyle(LiviiColor.secondaryInk)
                Spacer()
                Text("\(config.blockedAppIDs.count) selected")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
            .padding(.horizontal, LiviiSpacing.xxs)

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
            .liviiCardStyle()

            #if canImport(FamilyControls)
            screenTimeSyncFooter
            #endif
        }
    }

    var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LiviiSpacing.xs) {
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
                .font(LiviiTypography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(isSelected ? LiviiColor.cosmicLatteInk : LiviiColor.primaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected ? LiviiColor.cosmicLatte : LiviiColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : LiviiColor.divider, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    var customAppInputRow: some View {
        HStack(spacing: LiviiSpacing.xs) {
            TextField("Add another app name...", text: $customAppName)
                .font(.system(size: 15))
                .foregroundStyle(LiviiColor.primaryInk)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onSubmit { addCustomAppIfValid() }

            Button {
                addCustomAppIfValid()
            } label: {
                Text("Add")
                    .font(LiviiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(LiviiColor.cosmicLatteInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(LiviiColor.cosmicLatte, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(customAppName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, 10)
        .liviiCardStyle()
    }

    func appSelectionRow(_ app: BlockableAppItem) -> some View {
        let isBlocked = config.blockedAppIDs.contains(app.id)

        return Button {
            store.toggleApp(app.id)
        } label: {
            HStack(spacing: LiviiSpacing.sm) {
                Image(systemName: app.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isBlocked ? LiviiColor.cosmicLatteInk : LiviiColor.primaryInk)
                    .frame(width: 34, height: 34)
                    .background(
                        isBlocked ? LiviiColor.cosmicLatte : LiviiColor.canvas,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isBlocked ? Color.clear : LiviiColor.divider, lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text(app.category.displayName)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                Spacer(minLength: LiviiSpacing.xs)

                Image(systemName: isBlocked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isBlocked ? LiviiColor.hex("#D97248") : LiviiColor.tertiaryInk)
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(app.name), \(isBlocked ? "blocked" : "not blocked")")
    }

    #if canImport(FamilyControls)
    var screenTimeSyncFooter: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Button {
                Task {
                    await store.requestScreenTimeAuthorization()
                    if AuthorizationCenter.shared.authorizationStatus == .approved {
                        isShowingFamilyPicker = true
                    }
                }
            } label: {
                HStack(spacing: LiviiSpacing.xs) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Sync with iOS Screen Time")
                        .font(LiviiTypography.caption)
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.vertical, 12)
                .background(
                    LiviiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                        .strokeBorder(LiviiColor.divider, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            if let note = store.screenTimeStatusNote {
                Text(note)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .padding(.horizontal, LiviiSpacing.xxs)
            }
        }
        .padding(.top, LiviiSpacing.xs)
    }
    #endif

    func addCustomAppIfValid() {
        if store.addCustomApp(named: customAppName) {
            customAppName = ""
        }
    }
}

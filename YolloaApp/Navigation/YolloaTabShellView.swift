import SwiftUI

/// Floating Liquid Glass 4-tab capsule shell paired with the detached AI companion orb button.
public struct YolloaTabShellView<
    TodoContent: View,
    TodayContent: View,
    FocusContent: View,
    ProgressContent: View
>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Bindable private var router: AppRouter

    private let showProBanner: Bool
    private let onTapPro: (() -> Void)?
    private let onTapAICompanion: () -> Void
    private let todoContent: () -> TodoContent
    private let todayContent: () -> TodayContent
    private let focusContent: () -> FocusContent
    private let progressContent: () -> ProgressContent

    public init(
        router: AppRouter,
        showProBanner: Bool = false,
        onTapPro: (() -> Void)? = nil,
        onTapAICompanion: @escaping () -> Void,
        @ViewBuilder todo: @escaping () -> TodoContent,
        @ViewBuilder today: @escaping () -> TodayContent,
        @ViewBuilder focus: @escaping () -> FocusContent,
        @ViewBuilder progress: @escaping () -> ProgressContent
    ) {
        self.router = router
        self.showProBanner = showProBanner
        self.onTapPro = onTapPro
        self.onTapAICompanion = onTapAICompanion
        self.todoContent = todo
        self.todayContent = today
        self.focusContent = focus
        self.progressContent = progress
    }

    public var body: some View {
        activeTabContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(YolloaColor.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: YolloaSpacing.xs) {
                    if showProBanner, let onTapPro {
                        YolloaSupportProBanner(onTapPro: onTapPro)
                            .padding(.horizontal, YolloaSpacing.md)
                    }

                    YolloaFloatingTabDock(
                        selectedTab: router.selectedTab,
                        isAICompanionActive: false,
                        onSelectTab: selectTab,
                        onTapAICompanion: onTapAICompanion
                    )
                    .padding(.horizontal, YolloaSpacing.md)
                }
                .padding(.top, YolloaSpacing.xs)
                .padding(.bottom, YolloaSpacing.xs)
            }
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch router.selectedTab {
        case .todo:
            todoContent()
        case .today:
            todayContent()
        case .focus:
            focusContent()
        case .progress:
            progressContent()
        }
    }

    private func selectTab(_ tab: AppTab) {
        if router.selectedTab == tab {
            router.popToRoot()
            return
        }
        if reduceMotion {
            router.selectedTab = tab
        } else {
            withAnimation(.snappy(duration: 0.22)) {
                router.selectedTab = tab
            }
        }
    }
}

/// Shared floating 4-tab capsule dock paired with the detached 56x56 Cosmic Latte AI orb button.
public struct YolloaFloatingTabDock: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let selectedTab: AppTab?
    public let isAICompanionActive: Bool
    public let onSelectTab: (AppTab) -> Void
    public let onTapAICompanion: () -> Void

    public init(
        selectedTab: AppTab?,
        isAICompanionActive: Bool = false,
        onSelectTab: @escaping (AppTab) -> Void,
        onTapAICompanion: @escaping () -> Void
    ) {
        self.selectedTab = selectedTab
        self.isAICompanionActive = isAICompanionActive
        self.onSelectTab = onSelectTab
        self.onTapAICompanion = onTapAICompanion
    }

    public var body: some View {
        HStack(spacing: YolloaSpacing.sm) {
            tabCapsule

            Button(action: onTapAICompanion) {
                YolloaOrbMascotView(mood: .dockStylus, size: 48)
                    .frame(width: 56, height: 56)
                    .background(orbButtonBackground)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI planning companion")
            .accessibilityAddTraits(isAICompanionActive ? [.isSelected] : [])
            .accessibilityHint("Opens conversational AI planner")
        }
    }

    private var tabCapsule: some View {
        HStack(spacing: YolloaSpacing.xxs) {
            ForEach(AppTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, YolloaSpacing.xs)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(capsuleBackground)
    }

    @ViewBuilder
    private var capsuleBackground: some View {
        if reduceTransparency {
            Capsule()
                .fill(isAICompanionActive ? YolloaColor.aiSurfaceElevated : YolloaColor.elevatedSurface)
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isAICompanionActive ? YolloaColor.aiSurfaceBorder : YolloaColor.divider,
                            lineWidth: 1
                        )
                )
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                Capsule()
                    .fill(isAICompanionActive ? YolloaColor.aiSurfaceElevated.opacity(0.85) : .clear)
                    .glassEffect(.regular, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 0.75)
                    )
            } else {
                fallbackCapsuleBackground
            }
            #else
            fallbackCapsuleBackground
            #endif
        }
    }

    private var fallbackCapsuleBackground: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(
                Capsule()
                    .fill(isAICompanionActive ? YolloaColor.aiSurfaceElevated.opacity(0.65) : Color.clear)
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isAICompanionActive ? YolloaColor.aiSurfaceBorder : YolloaColor.divider.opacity(0.75),
                        lineWidth: 0.75
                    )
            )
            .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
    }

    @ViewBuilder
    private var orbButtonBackground: some View {
        let strokeColor = isAICompanionActive ? YolloaColor.cosmicLatte : YolloaColor.aiSurfaceBorder
        let strokeWidth: CGFloat = isAICompanionActive ? 1.5 : 0.75

        if reduceTransparency {
            Circle()
                .fill(YolloaColor.aiSurfaceElevated)
                .overlay(Circle().strokeBorder(strokeColor, lineWidth: strokeWidth))
        } else {
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(Circle().fill(YolloaColor.aiSurfaceElevated.opacity(0.55)))
                .overlay(Circle().strokeBorder(strokeColor, lineWidth: strokeWidth))
                .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 5)
        }
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = !isAICompanionActive && selectedTab == tab
        let inkColor: Color = if isAICompanionActive {
            YolloaColor.aiInactiveDockInk
        } else {
            isSelected ? YolloaColor.cosmicLatte : YolloaColor.secondaryInk
        }

        return Button {
            onSelectTab(tab)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: isAICompanionActive ? 19 : 16, weight: isSelected ? .bold : .medium))
                    .symbolRenderingMode(.hierarchical)

                if !isAICompanionActive {
                    Text(tab.title)
                        .font(.caption2.weight(isSelected ? .semibold : .medium))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(inkColor)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? YolloaColor.aiControlSurface : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Switches to \(tab.title) tab")
    }
}

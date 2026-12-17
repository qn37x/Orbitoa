import SwiftUI

/// Floating Liquid Glass 4-tab capsule shell paired with the detached AI companion orb button.
public struct OrbitoaTabShellView<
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
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: OrbitoaSpacing.xs) {
                    if showProBanner, let onTapPro {
                        OrbitoaSupportProBanner(onTapPro: onTapPro)
                            .padding(.horizontal, OrbitoaSpacing.md)
                    }

                    floatingDock
                        .padding(.horizontal, OrbitoaSpacing.md)
                }
                .padding(.top, OrbitoaSpacing.xs)
                .padding(.bottom, OrbitoaSpacing.xs)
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

    private var floatingDock: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            tabCapsule

            Button(action: onTapAICompanion) {
                OrbitoaOrbMascotView(mood: .idle, size: 44)
                    .frame(width: 56, height: 56)
                    .background(orbButtonBackground)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI planning companion")
            .accessibilityHint("Opens conversational AI planner")
        }
    }

    private var tabCapsule: some View {
        HStack(spacing: OrbitoaSpacing.xxs) {
            ForEach(AppTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.xs)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(capsuleBackground)
    }

    @ViewBuilder
    private var capsuleBackground: some View {
        if reduceTransparency {
            Capsule()
                .fill(OrbitoaColor.elevatedSurface)
                .overlay(
                    Capsule()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .strokeBorder(OrbitoaColor.divider.opacity(0.75), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 14, x: 0, y: 6)
        }
    }

    @ViewBuilder
    private var orbButtonBackground: some View {
        if reduceTransparency {
            Circle()
                .fill(OrbitoaColor.elevatedSurface)
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
        } else {
            Circle()
                .fill(.ultraThinMaterial)
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider.opacity(0.75), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.1), radius: 12, x: 0, y: 5)
        }
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = router.selectedTab == tab
        return Button {
            selectTab(tab)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                    .symbolRenderingMode(.hierarchical)

                Text(tab.title)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.secondaryInk)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                Capsule()
                    .fill(isSelected ? OrbitoaColor.lavenderSurface : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Switches to \(tab.title) tab")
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

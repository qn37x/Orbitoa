import SwiftUI

/// Native SwiftUI `TabView` root shell with iOS 26 Liquid Glass styling and detached AI companion orb button.
public struct YolloaTabShellView<
    TodoContent: View,
    TodayContent: View,
    FocusContent: View,
    ProgressContent: View
>: View {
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
        configuredTabView
            .tint(YolloaColor.warmCream)
            .overlay(alignment: .bottomTrailing) {
                aiCompanionFloatingButton
                    .padding(.trailing, YolloaSpacing.md)
                    .padding(.bottom, floatingOrbBottomPadding)
            }
    }

    private var baseTabView: some View {
        TabView(selection: $router.selectedTab) {
            Tab(AppTab.todo.title, systemImage: AppTab.todo.systemImage, value: AppTab.todo) {
                todoContent()
                    .background(YolloaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.today.title, systemImage: AppTab.today.systemImage, value: AppTab.today) {
                todayContent()
                    .background(YolloaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.focus.title, systemImage: AppTab.focus.systemImage, value: AppTab.focus) {
                focusContent()
                    .background(YolloaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.progress.title, systemImage: AppTab.progress.systemImage, value: AppTab.progress) {
                progressContent()
                    .background(YolloaColor.canvas.ignoresSafeArea())
            }
        }
    }

    @ViewBuilder
    private var configuredTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if showProBanner, let onTapPro {
                baseTabView
                    .tabBarMinimizeBehavior(.onScrollDown)
                    .tabViewBottomAccessory {
                        YolloaSupportProBanner(onTapPro: onTapPro)
                            .padding(.horizontal, YolloaSpacing.sm)
                    }
            } else {
                baseTabView
                    .tabBarMinimizeBehavior(.onScrollDown)
            }
        } else {
            legacyTabView
        }
        #else
        legacyTabView
        #endif
    }

    private var legacyTabView: some View {
        baseTabView
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showProBanner, let onTapPro {
                    YolloaSupportProBanner(onTapPro: onTapPro)
                        .padding(.horizontal, YolloaSpacing.md)
                        .padding(.bottom, YolloaSpacing.xs)
                }
            }
    }

    private var floatingOrbBottomPadding: CGFloat {
        showProBanner ? 124 : 64
    }

    private var aiCompanionFloatingButton: some View {
        YolloaGlassEffectContainer {
            Button(action: onTapAICompanion) {
                YolloaOrbMascotView(mood: .idle, size: 42)
                    .frame(width: 54, height: 54)
                    .yolloaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI planning companion")
            .accessibilityHint("Opens conversational AI planner")
        }
    }
}

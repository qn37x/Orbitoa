import SwiftUI

/// Native SwiftUI `TabView` root shell with iOS 26 Liquid Glass styling and detached AI companion orb button.
public struct OrbitoaTabShellView<
    TodoContent: View,
    TodayContent: View,
    FocusContent: View,
    ProgressContent: View
>: View {
    @Bindable private var router: AppRouter

    private let onTapAICompanion: () -> Void
    private let todoContent: () -> TodoContent
    private let todayContent: () -> TodayContent
    private let focusContent: () -> FocusContent
    private let progressContent: () -> ProgressContent

    public init(
        router: AppRouter,
        onTapAICompanion: @escaping () -> Void,
        @ViewBuilder todo: @escaping () -> TodoContent,
        @ViewBuilder today: @escaping () -> TodayContent,
        @ViewBuilder focus: @escaping () -> FocusContent,
        @ViewBuilder progress: @escaping () -> ProgressContent
    ) {
        self.router = router
        self.onTapAICompanion = onTapAICompanion
        self.todoContent = todo
        self.todayContent = today
        self.focusContent = focus
        self.progressContent = progress
    }

    public var body: some View {
        configuredTabView
            .tint(OrbitoaColor.warmCream)
            .overlay(alignment: .bottomTrailing) {
                aiCompanionFloatingButton
                    .padding(.trailing, OrbitoaSpacing.md)
                    .padding(.bottom, floatingOrbBottomPadding)
            }
    }

    private var baseTabView: some View {
        TabView(selection: $router.selectedTab) {
            Tab(AppTab.todo.title, systemImage: AppTab.todo.systemImage, value: AppTab.todo) {
                todoContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.today.title, systemImage: AppTab.today.systemImage, value: AppTab.today) {
                todayContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.focus.title, systemImage: AppTab.focus.systemImage, value: AppTab.focus) {
                focusContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.progress.title, systemImage: AppTab.progress.systemImage, value: AppTab.progress) {
                progressContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }
        }
    }

    @ViewBuilder
    private var configuredTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            baseTabView
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            baseTabView
        }
        #else
        baseTabView
        #endif
    }

    private var floatingOrbBottomPadding: CGFloat {
        64
    }

    private var aiCompanionFloatingButton: some View {
        OrbitoaGlassEffectContainer {
            Button(action: onTapAICompanion) {
                OrbitoaOrbMascotView(mood: .idle, size: 42)
                    .frame(width: 54, height: 54)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AI planning companion")
            .accessibilityHint("Opens conversational AI planner")
        }
    }
}
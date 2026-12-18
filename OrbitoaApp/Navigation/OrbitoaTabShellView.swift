import SwiftUI

private enum TabShellSelection: Hashable {
    case tab(AppTab)
    case aiCompanion
}

/// Native SwiftUI `TabView` root shell with iOS 26 Liquid Glass styling and non-overlapping AI companion trigger.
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
    }

    @ViewBuilder
    private var configuredTabView: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            ios26TabView
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            legacyTabView
        }
        #else
        legacyTabView
        #endif
    }

    private var tabSelectionBinding: Binding<TabShellSelection> {
        Binding(
            get: { .tab(router.selectedTab) },
            set: { newValue in
                switch newValue {
                case .tab(let tab):
                    router.selectedTab = tab
                case .aiCompanion:
                    onTapAICompanion()
                }
            }
        )
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var ios26TabView: some View {
        TabView(selection: tabSelectionBinding) {
            Tab(AppTab.todo.title, systemImage: AppTab.todo.systemImage, value: TabShellSelection.tab(.todo)) {
                todoContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.today.title, systemImage: AppTab.today.systemImage, value: TabShellSelection.tab(.today)) {
                todayContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.focus.title, systemImage: AppTab.focus.systemImage, value: TabShellSelection.tab(.focus)) {
                focusContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(AppTab.progress.title, systemImage: AppTab.progress.systemImage, value: TabShellSelection.tab(.progress)) {
                progressContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            }

            Tab(value: TabShellSelection.aiCompanion, role: .search) {
                Color.clear
            } label: {
                Label("Orbitoa AI", systemImage: "sparkles")
            }
        }
    }
    #endif

    private var legacyTabView: some View {
        TabView(selection: $router.selectedTab) {
            Tab(AppTab.todo.title, systemImage: AppTab.todo.systemImage, value: AppTab.todo) {
                legacyTabContainer {
                    todoContent()
                }
            }

            Tab(AppTab.today.title, systemImage: AppTab.today.systemImage, value: AppTab.today) {
                legacyTabContainer {
                    todayContent()
                }
            }

            Tab(AppTab.focus.title, systemImage: AppTab.focus.systemImage, value: AppTab.focus) {
                legacyTabContainer {
                    focusContent()
                }
            }

            Tab(AppTab.progress.title, systemImage: AppTab.progress.systemImage, value: AppTab.progress) {
                legacyTabContainer {
                    progressContent()
                }
            }
        }
    }

    private func legacyTabContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack {
                    Spacer()
                    aiCompanionFloatingButton
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.vertical, OrbitoaSpacing.xs)
            }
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
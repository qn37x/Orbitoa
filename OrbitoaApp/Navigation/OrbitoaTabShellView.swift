import SwiftUI

private enum TabShellSelection: Hashable {
    case tab(AppTab)
    case aiCompanion
}

/// Native SwiftUI `TabView` root shell with iOS 26 Liquid Glass styling and detached glowing AI tab.
public struct OrbitoaTabShellView<
    TodoContent: View,
    TodayContent: View,
    FocusContent: View,
    ProgressContent: View,
    AICompanionContent: View
>: View {
    @Bindable private var router: AppRouter

    private let onTapAICompanion: () -> Void
    private let todoContent: () -> TodoContent
    private let todayContent: () -> TodayContent
    private let focusContent: () -> FocusContent
    private let progressContent: () -> ProgressContent
    private let aiCompanionContent: () -> AICompanionContent
    private let embedsAICompanionTab: Bool

    public init(
        router: AppRouter,
        onTapAICompanion: @escaping () -> Void,
        @ViewBuilder todo: @escaping () -> TodoContent,
        @ViewBuilder today: @escaping () -> TodayContent,
        @ViewBuilder focus: @escaping () -> FocusContent,
        @ViewBuilder progress: @escaping () -> ProgressContent,
        @ViewBuilder aiCompanion: @escaping () -> AICompanionContent
    ) {
        self.router = router
        self.onTapAICompanion = onTapAICompanion
        self.todoContent = todo
        self.todayContent = today
        self.focusContent = focus
        self.progressContent = progress
        self.aiCompanionContent = aiCompanion
        self.embedsAICompanionTab = true
    }

    public init(
        router: AppRouter,
        onTapAICompanion: @escaping () -> Void,
        @ViewBuilder todo: @escaping () -> TodoContent,
        @ViewBuilder today: @escaping () -> TodayContent,
        @ViewBuilder focus: @escaping () -> FocusContent,
        @ViewBuilder progress: @escaping () -> ProgressContent
    ) where AICompanionContent == EmptyView {
        self.router = router
        self.onTapAICompanion = onTapAICompanion
        self.todoContent = todo
        self.todayContent = today
        self.focusContent = focus
        self.progressContent = progress
        self.aiCompanionContent = { EmptyView() }
        self.embedsAICompanionTab = false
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
            get: {
                if embedsAICompanionTab && router.isAICompanionSelected {
                    return .aiCompanion
                }
                return .tab(router.selectedTab)
            },
            set: { newValue in
                switch newValue {
                case .tab(let tab):
                    router.isAICompanionSelected = false
                    router.selectedTab = tab
                case .aiCompanion:
                    if embedsAICompanionTab {
                        router.isAICompanionSelected = true
                    } else {
                        onTapAICompanion()
                    }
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
                aiCompanionContent()
                    .background(OrbitoaColor.canvas.ignoresSafeArea())
            } label: {
                Label {
                    Text("Orbitoa AI")
                } icon: {
                    Image("OrbitoaAIAsteriskTab")
                        .renderingMode(.original)
                }
            }
        }
    }
    #endif

    private var legacyTabView: some View {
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

            if embedsAICompanionTab {
                Tab(value: TabShellSelection.aiCompanion) {
                    aiCompanionContent()
                        .background(OrbitoaColor.canvas.ignoresSafeArea())
                } label: {
                    Label {
                        Text("Orbitoa AI")
                    } icon: {
                        Image("OrbitoaAIAsteriskTab")
                            .renderingMode(.original)
                    }
                }
            }
        }
    }
}

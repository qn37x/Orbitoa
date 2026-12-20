import SwiftUI

/// Side menu listing persisted Orbitoa AI chat sessions matching the flat dark-charcoal drawer.
@MainActor
public struct AICompanionHistoryDrawerView: View {
    public let sessions: [OrbitoaChatSession]
    public let activeSessionID: UUID?
    public let onNewChat: () -> Void
    public let onSelectSession: (OrbitoaChatSession) -> Void
    public let onDeleteSession: (OrbitoaChatSession) -> Void
    public let onClose: () -> Void

    public init(
        sessions: [OrbitoaChatSession],
        activeSessionID: UUID?,
        onNewChat: @escaping () -> Void,
        onSelectSession: @escaping (OrbitoaChatSession) -> Void,
        onDeleteSession: @escaping (OrbitoaChatSession) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.sessions = sessions
        self.activeSessionID = activeSessionID
        self.onNewChat = onNewChat
        self.onSelectSession = onSelectSession
        self.onDeleteSession = onDeleteSession
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            drawerHeader
            sessionListSection
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.sm)
        .padding(.bottom, OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(OrbitoaColor.oledSurface.ignoresSafeArea())
    }
}

private extension AICompanionHistoryDrawerView {
    var drawerHeader: some View {
        HStack(alignment: .center) {
            Text("Chat history")
                .font(OrbitoaTypography.outfit(size: 24, weight: .semibold, relativeTo: .title2))
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            Button(action: onNewChat) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start new chat")
            .accessibilityHint("Creates a fresh Orbitoa AI conversation")
        }
    }

    @ViewBuilder
    var sessionListSection: some View {
        if sessions.isEmpty {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("No saved chats yet")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk.opacity(0.85))
                Text("Your conversations with Orbitoa stay private on this device.")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
            .padding(.top, OrbitoaSpacing.sm)
            Spacer()
        } else {
            List {
                ForEach(sessions, id: \.id) { session in
                    sessionRow(session)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                onDeleteSession(session)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    func sessionRow(_ session: OrbitoaChatSession) -> some View {
        let isActive = session.id == activeSessionID
        let shape = RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)

        return Button {
            onSelectSession(session)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(1)

                Text(relativeTimeText(for: session.updatedAt))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, isActive ? 12 : 4)
            .padding(.vertical, 10)
            .background(
                isActive ? OrbitoaColor.cosmicLatte.opacity(0.08) : Color.clear,
                in: shape
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                onDeleteSession(session)
            } label: {
                Label("Delete chat", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(session.title), \(relativeTimeText(for: session.updatedAt))")
    }

    func relativeTimeText(for date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

/// Legacy overlay wrapper retained for API compatibility.
@MainActor
public struct AICompanionHistoryDrawerOverlay: View {
    public let viewModel: AICompanionViewModel
    public let onClose: () -> Void

    public init(viewModel: AICompanionViewModel, onClose: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onClose = onClose
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            AICompanionHistoryDrawerView(
                sessions: viewModel.chatSessions,
                activeSessionID: viewModel.activeSessionID,
                onNewChat: {
                    _ = viewModel.startNewChat()
                    onClose()
                },
                onSelectSession: { session in
                    viewModel.selectSession(session)
                    onClose()
                },
                onDeleteSession: { session in
                    viewModel.deleteSession(session)
                },
                onClose: onClose
            )
            .frame(maxWidth: 300)
            .transition(.move(edge: .leading))
        }
    }
}

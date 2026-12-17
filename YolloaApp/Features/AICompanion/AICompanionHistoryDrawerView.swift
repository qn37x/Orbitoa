import SwiftUI

/// Side menu listing persisted Yolloa AI chat sessions with New, Switch, and Delete controls.
@MainActor
public struct AICompanionHistoryDrawerView: View {
    public let sessions: [YolloaChatSession]
    public let activeSessionID: UUID?
    public let onNewChat: () -> Void
    public let onSelectSession: (YolloaChatSession) -> Void
    public let onDeleteSession: (YolloaChatSession) -> Void
    public let onClose: () -> Void

    public init(
        sessions: [YolloaChatSession],
        activeSessionID: UUID?,
        onNewChat: @escaping () -> Void,
        onSelectSession: @escaping (YolloaChatSession) -> Void,
        onDeleteSession: @escaping (YolloaChatSession) -> Void,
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            drawerHeader
            newChatButton
            sessionListSection
        }
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.top, YolloaSpacing.lg)
        .padding(.bottom, YolloaSpacing.md)
        .frame(maxWidth: 310, maxHeight: .infinity, alignment: .topLeading)
        .background(YolloaColor.aiCanvas)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.1))
                .frame(width: 1)
                .ignoresSafeArea()
        }
    }
}

private extension AICompanionHistoryDrawerView {
    var drawerHeader: some View {
        HStack {
            Text("Chat History")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(Color.white)

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.1), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close chat history")
        }
    }

    var newChatButton: some View {
        Button(action: onNewChat) {
            HStack(spacing: YolloaSpacing.xs) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 15, weight: .semibold))
                Text("New Chat")
                    .font(YolloaTypography.cardTitle)
                Spacer()
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, YolloaSpacing.sm)
            .frame(minHeight: 44)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start new chat")
    }

    @ViewBuilder
    var sessionListSection: some View {
        if sessions.isEmpty {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("No saved chats yet")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(Color.white.opacity(0.85))
                Text("Your conversations with Yolloa stay private on this device.")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .padding(.top, YolloaSpacing.md)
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

    func sessionRow(_ session: YolloaChatSession) -> some View {
        let isActive = session.id == activeSessionID
        let count = session.messages.count
        let subtitle = count == 1 ? "1 message" : "\(count) messages"

        return HStack(spacing: YolloaSpacing.xs) {
            Button {
                onSelectSession(session)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.title)
                        .font(YolloaTypography.body)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(subtitle)
                        Text("•")
                        Text(session.updatedAt, style: .relative)
                    }
                    .font(YolloaTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.62))
                    .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onDeleteSession(session)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete \(session.title)")
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, YolloaSpacing.xs)
        .background(
            isActive ? Color.white.opacity(0.16) : Color.white.opacity(0.06),
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                .strokeBorder(Color.white.opacity(isActive ? 0.24 : 0.08), lineWidth: 1)
        )
    }
}

/// Full-screen dimmed backdrop + leading slide-in container for `AICompanionHistoryDrawerView`.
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
            Color.black.opacity(0.55)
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
            .transition(.move(edge: .leading))
        }
    }
}

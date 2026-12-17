import SwiftUI

/// Side menu listing persisted Orbitoa AI chat sessions with New, Switch, and Delete controls.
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            drawerHeader
            newChatButton
            sessionListSection
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.lg)
        .padding(.bottom, OrbitoaSpacing.md)
        .frame(maxWidth: 310, maxHeight: .infinity, alignment: .topLeading)
        .background(OrbitoaColor.aiCanvas)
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
                .font(OrbitoaTypography.editorialHeadline)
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
            HStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 15, weight: .semibold))
                Text("New Chat")
                    .font(OrbitoaTypography.cardTitle)
                Spacer()
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, OrbitoaSpacing.sm)
            .frame(minHeight: 44)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start new chat")
    }

    @ViewBuilder
    var sessionListSection: some View {
        if sessions.isEmpty {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("No saved chats yet")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(Color.white.opacity(0.85))
                Text("Your conversations with Orbitoa stay private on this device.")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .padding(.top, OrbitoaSpacing.md)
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
        let count = session.messages.count
        let subtitle = count == 1 ? "1 message" : "\(count) messages"

        return HStack(spacing: OrbitoaSpacing.xs) {
            Button {
                onSelectSession(session)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(session.title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(subtitle)
                        Text("•")
                        Text(session.updatedAt, style: .relative)
                    }
                    .font(OrbitoaTypography.caption)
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
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(
            isActive ? Color.white.opacity(0.16) : Color.white.opacity(0.06),
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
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
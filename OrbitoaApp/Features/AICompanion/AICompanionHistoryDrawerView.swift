import SwiftUI

/// Side menu listing persisted Orbitoa AI chat sessions matching the reference dark-charcoal drawer.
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
        .background(OrbitoaColor.hex("#161616").ignoresSafeArea())
    }
}

private extension AICompanionHistoryDrawerView {
    var drawerHeader: some View {
        HStack(alignment: .center) {
            Text("Chat history")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color.white)

            Spacer()

            Button(action: onNewChat) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Color.white)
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
                    .foregroundStyle(Color.white.opacity(0.85))
                Text("Your conversations with Orbitoa stay private on this device.")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.55))
            }
            .padding(.top, OrbitoaSpacing.sm)
            Spacer()
        } else {
            List {
                ForEach(sessions, id: \.id) { session in
                    sessionRow(session)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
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
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return Button {
            onSelectSession(session)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(session.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)

                Text(relativeTimeText(for: session.updatedAt))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.black, in: shape)
            .overlay(
                shape.strokeBorder(
                    isActive ? Color.white.opacity(0.14) : Color.clear,
                    lineWidth: 1
                )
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

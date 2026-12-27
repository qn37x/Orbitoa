import SwiftUI

/// Side menu listing persisted Livii AI chat sessions matching the flat dark-charcoal drawer.
@MainActor
public struct AICompanionHistoryDrawerView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    public let sessions: [LiviiChatSession]
    public let activeSessionID: UUID?
    public let onNewChat: () -> Void
    public let onSelectSession: (LiviiChatSession) -> Void
    public let onDeleteSession: (LiviiChatSession) -> Void
    public let onClose: () -> Void

    public init(
        sessions: [LiviiChatSession],
        activeSessionID: UUID?,
        onNewChat: @escaping () -> Void,
        onSelectSession: @escaping (LiviiChatSession) -> Void,
        onDeleteSession: @escaping (LiviiChatSession) -> Void,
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
        VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
            drawerHeader
            sessionListSection
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.top, LiviiSpacing.sm)
        .padding(.bottom, LiviiSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LiviiColor.oledSurface.ignoresSafeArea())
    }
}

private extension AICompanionHistoryDrawerView {
    var drawerHeader: some View {
        HStack(alignment: .center) {
            Text("Chat history")
                .font(LiviiTypography.outfit(size: 24, weight: .semibold, relativeTo: .title2))
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer()

            Button(action: onNewChat) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start new chat")
            .accessibilityHint("Creates a fresh Livii AI conversation")
        }
    }

    @ViewBuilder
    var sessionListSection: some View {
        if sessions.isEmpty {
            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("No saved chats yet")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk.opacity(0.85))
                Text("Your conversations with Livii stay private on this device.")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
            .padding(.top, LiviiSpacing.sm)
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

    func sessionRow(_ session: LiviiChatSession) -> some View {
        let isActive = session.id == activeSessionID
        let shape = RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)

        return Button {
            onSelectSession(session)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(1)

                Text(relativeTimeText(for: session.updatedAt))
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, isActive ? 12 : 4)
            .padding(.vertical, 10)
            .background(
                isActive ? LiviiColor.cosmicLatte.opacity(0.08) : Color.clear,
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

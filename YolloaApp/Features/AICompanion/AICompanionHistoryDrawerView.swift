import Foundation
import SwiftUI

/// Slide-over chat history drawer listing persisted AI Companion sessions.
public struct AICompanionHistoryDrawerView: View {
    public let sessions: [AICompanionThreadRecord]
    public let activeSessionID: UUID?
    public let onNewChat: () -> Void
    public let onSelectSession: (AICompanionThreadRecord) -> Void
    public let onDeleteSession: (AICompanionThreadRecord) -> Void

    public init(
        sessions: [AICompanionThreadRecord],
        activeSessionID: UUID?,
        onNewChat: @escaping () -> Void,
        onSelectSession: @escaping (AICompanionThreadRecord) -> Void,
        onDeleteSession: @escaping (AICompanionThreadRecord) -> Void
    ) {
        self.sessions = sessions
        self.activeSessionID = activeSessionID
        self.onNewChat = onNewChat
        self.onSelectSession = onSelectSession
        self.onDeleteSession = onDeleteSession
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
                .padding(.horizontal, YolloaSpacing.lg)
                .padding(.top, YolloaSpacing.sm)

            if sessions.isEmpty {
                emptyState
            } else {
                sessionList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(YolloaColor.aiDrawerCanvas.ignoresSafeArea())
    }

    private var headerRow: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Text("Chat history")
                .font(YolloaTypography.aiDrawerTitle)
                .foregroundStyle(Color.white)

            Spacer(minLength: YolloaSpacing.xs)

            Button(action: onNewChat) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(YolloaColor.hex("#242426"), in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New chat")
            .accessibilityHint("Saves current conversation and starts a fresh chat")
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("No previous chats yet")
                .font(YolloaTypography.aiHistoryRowDate)
                .foregroundStyle(YolloaColor.aiInactiveDockInk)
        }
        .padding(.horizontal, YolloaSpacing.lg)
        .padding(.top, YolloaSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var sessionList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                ForEach(sessions, id: \.id) { session in
                    sessionRow(for: session)
                }
            }
            .padding(.horizontal, YolloaSpacing.lg)
            .padding(.top, YolloaSpacing.xl)
            .padding(.bottom, 100)
        }
    }

    private func sessionRow(for session: AICompanionThreadRecord) -> some View {
        let isSelected = session.id == activeSessionID
        return Button {
            onSelectSession(session)
        } label: {
            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(session.title)
                    .font(YolloaTypography.aiHistoryRowTitle)
                    .foregroundStyle(isSelected ? YolloaColor.cosmicLatte : Color.white)
                    .lineLimit(1)

                Text(Self.formattedRelativeDate(session.updatedAt))
                    .font(YolloaTypography.aiHistoryRowDate)
                    .foregroundStyle(YolloaColor.aiInactiveDockInk)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                onDeleteSession(session)
            } label: {
                Label("Delete chat", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(session.title), \(Self.formattedRelativeDate(session.updatedAt))")
        .accessibilityHint("Opens this saved conversation")
    }

    public static func formattedRelativeDate(_ date: Date, relativeTo now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "today"
        }
        if calendar.isDateInYesterday(date) {
            return "yesterday"
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

#Preview("Chat History Drawer") {
    AICompanionHistoryDrawerView(
        sessions: AICompanionMockData.sampleHistoryRecords,
        activeSessionID: nil,
        onNewChat: {},
        onSelectSession: { _ in },
        onDeleteSession: { _ in }
    )
    .frame(width: 290)
    .preferredColorScheme(.dark)
}

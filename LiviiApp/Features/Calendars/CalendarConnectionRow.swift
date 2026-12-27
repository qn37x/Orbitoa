import SwiftUI

/// Row displaying a connected Apple or Google calendar feed with sync and visibility controls.
public struct CalendarConnectionRow: View {
    public let connection: CalendarConnection
    public let onToggleEnabled: () -> Void
    public let onToggleVisibility: () -> Void

    public init(
        connection: CalendarConnection,
        onToggleEnabled: @escaping () -> Void,
        onToggleVisibility: @escaping () -> Void
    ) {
        self.connection = connection
        self.onToggleEnabled = onToggleEnabled
        self.onToggleVisibility = onToggleVisibility
    }

    public var body: some View {
        HStack(spacing: LiviiSpacing.sm) {
            colorBadge
            feedDetails
            Spacer(minLength: LiviiSpacing.xs)
            visibilityButton
            enabledToggleButton
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle(cornerRadius: LiviiRadius.md)
        .accessibilityElement(children: .contain)
    }

    private var colorBadge: some View {
        ZStack {
            Circle()
                .fill(LiviiColor.hex(connection.colorHex).opacity(0.22))
                .frame(width: 44, height: 44)

            Circle()
                .fill(LiviiColor.hex(connection.colorHex))
                .frame(width: 18, height: 18)
                .overlay(
                    Circle()
                        .strokeBorder(LiviiColor.elevatedSurface, lineWidth: 2)
                )
        }
        .accessibilityHidden(true)
    }

    private var feedDetails: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
            HStack(spacing: LiviiSpacing.xs) {
                Text(connection.calendarTitle)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(1)

                if !connection.isEnabled {
                    Text("Paused")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                        .padding(.horizontal, LiviiSpacing.xs)
                        .padding(.vertical, 2)
                        .background(LiviiColor.lavenderSurface, in: Capsule())
                }
            }

            Text(connection.accountEmail)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
                .lineLimit(1)

            Text(syncTimestampLabel)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.tertiaryInk)
                .lineLimit(1)
        }
    }

    private var visibilityButton: some View {
        Button(action: onToggleVisibility) {
            Image(systemName: connection.isVisibleInTimeline ? "eye.fill" : "eye.slash")
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(
                    connection.isVisibleInTimeline
                        ? LiviiColor.periwinkleAccent
                        : LiviiColor.tertiaryInk
                )
                .frame(width: 44, height: 44)
                .background(LiviiColor.lavenderSurface.opacity(0.65), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Timeline visibility for \(connection.calendarTitle)")
        .accessibilityValue(connection.isVisibleInTimeline ? "Visible on Today" : "Hidden from Today")
        .accessibilityHint("Double tap to toggle timeline overlay")
    }

    private var enabledToggleButton: some View {
        Button(action: onToggleEnabled) {
            Image(systemName: connection.isEnabled ? "checkmark.circle.fill" : "circle")
                .font(.system(.title3, weight: .semibold))
                .foregroundStyle(
                    connection.isEnabled ? LiviiColor.success : LiviiColor.tertiaryInk
                )
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Enable sync for \(connection.calendarTitle)")
        .accessibilityValue(connection.isEnabled ? "Enabled" : "Paused")
        .accessibilityHint("Double tap to pause or resume calendar sync")
    }

    private var syncTimestampLabel: String {
        guard let lastSyncedAt = connection.lastSyncedAt else {
            return "Not synced yet"
        }
        let formatted = lastSyncedAt.formatted(date: .omitted, time: .shortened)
        return "Synced \(formatted)"
    }
}

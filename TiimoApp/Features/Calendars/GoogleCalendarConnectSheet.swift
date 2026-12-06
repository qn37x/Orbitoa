import SwiftUI

/// Onboarding and permission preview sheet for linking a Google Calendar account.
public struct GoogleCalendarConnectSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding public var emailInput: String

    public let isConnecting: Bool
    public let errorMessage: String?
    public let onConnect: (String) -> Void

    public init(
        emailInput: Binding<String>,
        isConnecting: Bool = false,
        errorMessage: String? = nil,
        onConnect: @escaping (String) -> Void
    ) {
        _emailInput = emailInput
        self.isConnecting = isConnecting
        self.errorMessage = errorMessage
        self.onConnect = onConnect
    }

    private var canSubmit: Bool {
        !isConnecting && !emailInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    headerCard
                    emailInputCard
                    permissionsCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    TiimoPrimaryButton(
                        title: isConnecting ? "Connecting..." : "Connect Google Calendar",
                        trailingSystemImage: isConnecting ? "hourglass" : "arrow.right",
                        isEnabled: canSubmit
                    ) {
                        onConnect(emailInput)
                    }
                    .accessibilityHint("Links your Google Calendar feeds for read-only overlay")
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas)
            .navigationTitle("Google Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(mood: .waving, size: 52)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text("Connect Google Calendar")
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text("See meetings alongside your gentle daily plan without leaving Tiimo.")
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
    }

    private var emailInputCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Google account email")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)

            TextField("alex@gmail.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.emailAddress)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 48)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                        .strokeBorder(TiimoColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Google account email")
                .accessibilityHint("Enter your Gmail or Google Workspace email address")
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("WHAT TIIMO ACCESSES")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            permissionRow(
                icon: "eye",
                title: "Read-only timeline overlay",
                subtitle: "Events appear in Today without modifying your Google Calendar."
            )
            Divider()
            permissionRow(
                icon: "hand.raised",
                title: "Disconnect anytime",
                subtitle: "Pause visibility or remove any connected feed with one swipe."
            )
            Divider()
            permissionRow(
                icon: "lock.shield",
                title: "Stored locally on device",
                subtitle: "Your schedule stays private inside your local Tiimo workspace."
            )
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: TiimoSpacing.sm) {
            TiimoIconBadge(icon: icon, isSystemImage: true, color: .mint, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text(subtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(TiimoColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.destructive)
        }
        .padding(TiimoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TiimoColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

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
                VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                    headerCard
                    emailInputCard
                    permissionsCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    LiviiPrimaryButton(
                        title: isConnecting ? "Connecting..." : "Connect Google Calendar",
                        trailingSystemImage: isConnecting ? "hourglass" : "arrow.right",
                        isEnabled: canSubmit
                    ) {
                        onConnect(emailInput)
                    }
                    .accessibilityHint("Links your Google Calendar feeds for read-only overlay")
                }
                .padding(LiviiSpacing.md)
            }
            .background(LiviiColor.canvas)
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
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.md) {
                LiviiOrbMascotView(mood: .waving, size: 52)

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text("Connect Google Calendar")
                        .font(LiviiTypography.editorialHeadline)
                        .foregroundStyle(LiviiColor.primaryInk)

                    Text("See meetings alongside your gentle daily plan without leaving Livii.")
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
            }
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LiviiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
    }

    private var emailInputCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Text("Google account email")
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.secondaryInk)

            TextField("alex@gmail.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.emailAddress)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.md)
                .frame(minHeight: 48)
                .background(
                    LiviiColor.canvas,
                    in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                        .strokeBorder(LiviiColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Google account email")
                .accessibilityHint("Enter your Gmail or Google Workspace email address")
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("WHAT LIVII ACCESSES")
                .font(LiviiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(LiviiColor.secondaryInk)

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
                subtitle: "Your schedule stays private inside your local Livii workspace."
            )
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(icon: icon, isSystemImage: true, color: .mint, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)

                Text(subtitle)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(LiviiColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.destructive)
        }
        .padding(LiviiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LiviiColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

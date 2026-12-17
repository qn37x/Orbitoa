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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    headerCard
                    emailInputCard
                    permissionsCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    OrbitoaPrimaryButton(
                        title: isConnecting ? "Connecting..." : "Connect Google Calendar",
                        trailingSystemImage: isConnecting ? "hourglass" : "arrow.right",
                        isEnabled: canSubmit
                    ) {
                        onConnect(emailInput)
                    }
                    .accessibilityHint("Links your Google Calendar feeds for read-only overlay")
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas)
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .waving, size: 52)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("Connect Google Calendar")
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("See meetings alongside your gentle daily plan without leaving Orbitoa.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
    }

    private var emailInputCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("Google account email")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            TextField("alex@gmail.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.emailAddress)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.md)
                .frame(minHeight: 48)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Google account email")
                .accessibilityHint("Enter your Gmail or Google Workspace email address")
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("WHAT ORBITOA ACCESSES")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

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
                subtitle: "Your schedule stays private inside your local Orbitoa workspace."
            )
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: icon, isSystemImage: true, color: .mint, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text(subtitle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(OrbitoaColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.destructive)
        }
        .padding(OrbitoaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            OrbitoaColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

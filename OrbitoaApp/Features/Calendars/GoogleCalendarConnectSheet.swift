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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                    headerCard
                    emailInputCard
                    permissionsCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    YolloaPrimaryButton(
                        title: isConnecting ? "Connecting..." : "Connect Google Calendar",
                        trailingSystemImage: isConnecting ? "hourglass" : "arrow.right",
                        isEnabled: canSubmit
                    ) {
                        onConnect(emailInput)
                    }
                    .accessibilityHint("Links your Google Calendar feeds for read-only overlay")
                }
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(mood: .waving, size: 52)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text("Connect Google Calendar")
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("See meetings alongside your gentle daily plan without leaving Yolloa.")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
    }

    private var emailInputCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Google account email")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)

            TextField("alex@gmail.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.emailAddress)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 48)
                .background(
                    YolloaColor.canvas,
                    in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                        .strokeBorder(YolloaColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Google account email")
                .accessibilityHint("Enter your Gmail or Google Workspace email address")
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("WHAT YOLLOA ACCESSES")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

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
                subtitle: "Your schedule stays private inside your local Yolloa workspace."
            )
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: YolloaSpacing.sm) {
            YolloaIconBadge(icon: icon, isSystemImage: true, color: .mint, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text(subtitle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(YolloaColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.destructive)
        }
        .padding(YolloaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            YolloaColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

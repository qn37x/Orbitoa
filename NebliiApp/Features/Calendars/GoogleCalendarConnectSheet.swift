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
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    headerCard
                    emailInputCard
                    permissionsCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    NebliiPrimaryButton(
                        title: isConnecting ? "Connecting..." : "Connect Google Calendar",
                        trailingSystemImage: isConnecting ? "hourglass" : "arrow.right",
                        isEnabled: canSubmit
                    ) {
                        onConnect(emailInput)
                    }
                    .accessibilityHint("Links your Google Calendar feeds for read-only overlay")
                }
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: .waving, size: 52)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("Connect Google Calendar")
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text("See meetings alongside your gentle daily plan without leaving Neblii.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            NebliiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
    }

    private var emailInputCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Google account email")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)

            TextField("alex@gmail.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .textContentType(.emailAddress)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 48)
                .background(
                    NebliiColor.canvas,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Google account email")
                .accessibilityHint("Enter your Gmail or Google Workspace email address")
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("WHAT NEBLII ACCESSES")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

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
                subtitle: "Your schedule stays private inside your local Neblii workspace."
            )
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            NebliiIconBadge(icon: icon, isSystemImage: true, color: .mint, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text(subtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(NebliiColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.destructive)
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            NebliiColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

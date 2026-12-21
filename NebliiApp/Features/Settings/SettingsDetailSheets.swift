import SwiftUI
#if canImport(UserNotifications)
import UserNotifications
#endif

/// Sheet for editing `UserProfile.displayName` from both Progress and Settings.
public struct EditProfileNameSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var nameDraft: String
    @State private var validationError: String?

    public let onSave: (String) -> Bool

    public init(initialName: String, onSave: @escaping (String) -> Bool) {
        _nameDraft = State(initialValue: initialName)
        self.onSave = onSave
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                Text("Choose how your name appears in Progress and Settings.")
                    .font(NebliiTypography.bodyRegular)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("Profile name", text: $nameDraft)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 50)
                    .background(
                        NebliiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Profile name")

                if let validationError {
                    Text(validationError)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.destructive)
                }

                Spacer()

                NebliiPrimaryButton(title: "Save", action: save)
            }
            .padding(NebliiSpacing.md)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle("Edit profile name")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            validationError = "Profile name cannot be empty."
            return
        }
        guard trimmed.count <= 60 else {
            validationError = "Profile name must be 60 characters or fewer."
            return
        }
        if onSave(trimmed) {
            dismiss()
        } else {
            validationError = "Couldn't save profile name right now."
        }
    }
}

/// Sheet for updating `UserProfile.email` with format validation.
public struct ChangeEmailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var emailDraft: String
    @State private var validationError: String?

    public let onSave: (String) -> Bool

    public init(initialEmail: String, onSave: @escaping (String) -> Bool) {
        _emailDraft = State(initialValue: initialEmail)
        self.onSave = onSave
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                Text("Update the email associated with your local Neblii profile.")
                    .font(NebliiTypography.bodyRegular)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("name@example.com", text: $emailDraft)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(save)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 50)
                    .background(
                        NebliiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Email address")

                if let validationError {
                    Text(validationError)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.destructive)
                }

                Spacer()

                NebliiPrimaryButton(title: "Save Email", action: save)
            }
            .padding(NebliiSpacing.md)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle("Change email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        let trimmed = emailDraft.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard SettingsViewModel.isValidEmail(trimmed) else {
            validationError = "Enter a valid email address."
            return
        }
        if onSave(trimmed) {
            dismiss()
        } else {
            validationError = "Couldn't save email right now."
        }
    }
}

/// Generic single-select preference sheet for Font settings, Theme, App icon, and Sounds.
public struct SettingsOptionPickerSheet<Option: Identifiable & Hashable>: View {
    @Environment(\.dismiss) private var dismiss

    public let title: String
    public let options: [Option]
    public let selected: Option
    public let titleForOption: (Option) -> String
    public let subtitleForOption: (Option) -> String
    public let onSelect: (Option) -> Void

    public init(
        title: String,
        options: [Option],
        selected: Option,
        titleForOption: @escaping (Option) -> String,
        subtitleForOption: @escaping (Option) -> String,
        onSelect: @escaping (Option) -> Void
    ) {
        self.title = title
        self.options = options
        self.selected = selected
        self.titleForOption = titleForOption
        self.subtitleForOption = subtitleForOption
        self.onSelect = onSelect
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        let isSelected = option == selected
                        Button {
                            onSelect(option)
                            dismiss()
                        } label: {
                            HStack(spacing: NebliiSpacing.sm) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(titleForOption(option))
                                        .font(.system(size: 16, weight: .medium, design: .default))
                                        .foregroundStyle(NebliiColor.primaryInk)
                                    Text(subtitleForOption(option))
                                        .font(NebliiTypography.cardSubtitle)
                                        .foregroundStyle(NebliiColor.secondaryInk)
                                }

                                Spacer(minLength: NebliiSpacing.xs)

                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(NebliiColor.cosmicLatte)
                                }
                            }
                            .padding(.horizontal, NebliiSpacing.md)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])

                        if index < options.count - 1 {
                            SettingsRowDivider()
                        }
                    }
                }
                .background(
                    NebliiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Notifications settings sheet toggling `UserProfile.notificationsEnabled` and surfacing permission status.
public struct SettingsNotificationsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isEnabled: Bool
    @State private var permissionStatusText: String = "Checking system permission…"

    public let onToggle: (Bool) -> Void

    public init(isEnabled: Bool, onToggle: @escaping (Bool) -> Void) {
        _isEnabled = State(initialValue: isEnabled)
        self.onToggle = onToggle
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                VStack(spacing: 0) {
                    Toggle(
                        "Task & focus reminders",
                        isOn: Binding(
                            get: { isEnabled },
                            set: { newValue in
                                isEnabled = newValue
                                onToggle(newValue)
                            }
                        )
                    )
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .tint(NebliiColor.cosmicLatte)
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.vertical, 14)
                    .frame(minHeight: 52)

                    SettingsRowDivider()

                    HStack {
                        Text("iOS permission")
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundStyle(NebliiColor.primaryInk)
                        Spacer()
                        Text(permissionStatusText)
                            .font(.system(size: 15, weight: .regular, design: .default))
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.vertical, 14)
                    .frame(minHeight: 52)
                }
                .background(
                    NebliiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )

                Spacer()
            }
            .padding(NebliiSpacing.md)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
            .task {
                await refreshPermissionStatus()
            }
        }
        .presentationDetents([.medium])
    }

    private func refreshPermissionStatus() async {
        permissionStatusText = await Self.fetchNotificationPermissionText()
    }

    private nonisolated static func fetchNotificationPermissionText() async -> String {
        #if canImport(UserNotifications)
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let text: String
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    text = "Allowed"
                case .denied:
                    text = "Disabled in iOS Settings"
                case .notDetermined:
                    text = "Not requested"
                @unknown default:
                    text = "Unknown"
                }
                continuation.resume(returning: text)
            }
        }
        #else
        return "Local only"
        #endif
    }
}

/// Offer code redemption entry sheet.
public struct RedeemOfferCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var codeDraft: String = ""
    @State private var validationError: String?

    public let onRedeem: (String) -> Bool

    public init(onRedeem: @escaping (String) -> Bool) {
        self.onRedeem = onRedeem
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                Text("Enter an Neblii offer code to unlock perks on this device.")
                    .font(NebliiTypography.bodyRegular)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("NEBLII-2026", text: $codeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(redeem)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 50)
                    .background(
                        NebliiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Offer code")

                if let validationError {
                    Text(validationError)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.destructive)
                }

                Spacer()

                NebliiPrimaryButton(title: "Redeem Code", action: redeem)
            }
            .padding(NebliiSpacing.md)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle("Redeem offer code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func redeem() {
        if onRedeem(codeDraft) {
            dismiss()
        } else {
            validationError = "Enter a valid offer code (at least 4 characters)."
        }
    }
}

/// Lightweight dismissible Neblii Pro overview sheet for locked rows and the floating Pro banner.
public struct NebliiProInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let featureTitle: String

    public init(featureTitle: String = "Neblii Pro") {
        self.featureTitle = featureTitle
    }

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                HStack(spacing: NebliiSpacing.sm) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(NebliiColor.cosmicLatteInk)
                        .frame(width: 44, height: 44)
                        .background(NebliiColor.cosmicLatte, in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(featureTitle)
                            .font(NebliiTypography.modalNavTitle)
                            .foregroundStyle(NebliiColor.primaryInk)
                        Text("Make more room for your plans")
                            .font(NebliiTypography.cardSubtitle)
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }
                }

                VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                    featureBullet("Multiple local profiles for work, study, and home")
                    featureBullet("Two-way Apple Reminders sync alongside your calendars")
                    featureBullet("Custom themes, app icons, and expanded focus soundscapes")
                }
                .padding(NebliiSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nebliiCardStyle()

                Spacer()

                NebliiPrimaryButton(title: "Got it") {
                    dismiss()
                }
            }
            .padding(NebliiSpacing.md)
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle("Neblii Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(NebliiColor.primaryInk)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func featureBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: NebliiSpacing.xs) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(NebliiColor.cosmicLatte)
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.bodyRegular)
                .foregroundStyle(NebliiColor.primaryInk)
        }
    }
}

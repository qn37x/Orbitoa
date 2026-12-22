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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                Text("Stored only on this device and used solely so Orbitoa knows how to address you.")
                    .font(OrbitoaTypography.bodyRegular)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                TextField("Your name", text: $nameDraft)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .onSubmit(save)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 50)
                    .background(
                        OrbitoaColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Profile name")

                if let validationError {
                    Text(validationError)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.destructive)
                }

                Spacer()

                OrbitoaPrimaryButton(title: "Save", action: save)
            }
            .padding(OrbitoaSpacing.md)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationTitle("Your name")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(OrbitoaColor.primaryInk)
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
                            HStack(spacing: OrbitoaSpacing.sm) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(titleForOption(option))
                                        .font(.system(size: 16, weight: .medium, design: .default))
                                        .foregroundStyle(OrbitoaColor.primaryInk)
                                    Text(subtitleForOption(option))
                                        .font(OrbitoaTypography.cardSubtitle)
                                        .foregroundStyle(OrbitoaColor.secondaryInk)
                                }

                                Spacer(minLength: OrbitoaSpacing.xs)

                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(OrbitoaColor.warmCream)
                                }
                            }
                            .padding(.horizontal, OrbitoaSpacing.md)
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
                    OrbitoaColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(OrbitoaColor.primaryInk)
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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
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
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .tint(OrbitoaColor.warmCream)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.vertical, 14)
                    .frame(minHeight: 52)

                    SettingsRowDivider()

                    HStack {
                        Text("iOS permission")
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundStyle(OrbitoaColor.primaryInk)
                        Spacer()
                        Text(permissionStatusText)
                            .font(.system(size: 15, weight: .regular, design: .default))
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                    }
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .padding(.vertical, 14)
                    .frame(minHeight: 52)
                }
                .background(
                    OrbitoaColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )

                Spacer()
            }
            .padding(OrbitoaSpacing.md)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(OrbitoaColor.primaryInk)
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


/// Unlocked local Apple Reminders integration overview sheet.
public struct AppleRemindersInfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                HStack(spacing: OrbitoaSpacing.md) {
                    OrbitoaIconBadge(
                        icon: "checklist",
                        isSystemImage: true,
                        color: .mint,
                        size: 48
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apple Reminders")
                            .font(OrbitoaTypography.editorialHeadline)
                            .foregroundStyle(OrbitoaColor.primaryInk)
                        Text("Included with Orbitoa — stays 100% on your device")
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                    }
                }

                Text(
                    "Connect Apple Reminders via EventKit to keep your on-device lists in sync "
                        + "without cloud accounts or recurring fees."
                )
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)

                Spacer()

                OrbitoaPrimaryButton(title: "Done") {
                    dismiss()
                }
            }
            .padding(OrbitoaSpacing.md)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationTitle("Apple Reminders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

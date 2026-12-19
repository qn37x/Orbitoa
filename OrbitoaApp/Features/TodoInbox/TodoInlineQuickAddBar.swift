import SwiftUI

/// Inline iOS 26 Liquid Glass quick-add bar matching the reference quick-capture drawer above the keyboard.
struct TodoInlineQuickAddBar: View {
    @FocusState private var isTitleFocused: Bool

    @Binding var title: String
    @Binding var selectedListID: UUID?
    @Binding var durationMinutes: Int
    let lists: [TaskList]
    let isListeningVoice: Bool
    let onOpenFullComposer: () -> Void
    let onToggleVoice: () -> Void
    let onSave: () -> Void
    let onDismiss: () -> Void

    private static let quickDurations: [Int] = [5, 10, 15, 25, 30, 45, 60]

    private var hasTitle: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var activeListLabel: String {
        if let selectedListID,
           let matched = lists.first(where: { $0.id == selectedListID }) {
            return matched.name.uppercased()
        }
        return "TO-DO"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            TextField(
                "",
                text: $title,
                prompt: Text(isListeningVoice ? "Listening…" : "Just one thing")
                    .foregroundStyle(Color.white.opacity(0.65)),
                axis: .vertical
            )
            .font(.system(size: 20, weight: .regular))
            .foregroundStyle(OrbitoaColor.primaryInk)
            .tint(OrbitoaColor.warmCream)
            .lineLimit(1...3)
            .focused($isTitleFocused)
            .submitLabel(.done)
            .onSubmit {
                if hasTitle {
                    onSave()
                } else {
                    onDismiss()
                }
            }
            .accessibilityLabel("Quick task title")

            HStack(spacing: OrbitoaSpacing.xs) {
                listPickerPill
                durationPickerPill
                moreOptionsButton

                Spacer(minLength: OrbitoaSpacing.xs)

                scanButton
                primaryActionButton
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.md)
        .padding(.bottom, OrbitoaSpacing.sm)
        .orbitoaGlassSurface(cornerRadius: 26)
        .padding(.horizontal, OrbitoaSpacing.xs)
        .padding(.bottom, OrbitoaSpacing.xs)
        .onAppear {
            isTitleFocused = true
        }
    }
}

private extension TodoInlineQuickAddBar {
    var listPickerPill: some View {
        Menu {
            Button {
                selectedListID = nil
            } label: {
                Label("To-do", systemImage: selectedListID == nil ? "checkmark" : "checklist")
            }

            ForEach(lists) { list in
                Button {
                    selectedListID = list.id
                } label: {
                    Label(
                        list.name,
                        systemImage: selectedListID == list.id ? "checkmark" : "folder"
                    )
                }
            }
        } label: {
            Text(activeListLabel)
                .font(.system(size: 12, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Color.white.opacity(0.1), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .accessibilityLabel("List: \(activeListLabel)")
    }

    var durationPickerPill: some View {
        Menu {
            ForEach(Self.quickDurations, id: \.self) { minutes in
                Button {
                    durationMinutes = minutes
                } label: {
                    let label = "\(minutes)m"
                    if durationMinutes == minutes {
                        Label(label, systemImage: "checkmark")
                    } else {
                        Text(label)
                    }
                }
            }
        } label: {
            Text("\(durationMinutes)M")
                .font(.system(size: 12, weight: .bold).monospacedDigit())
                .tracking(0.4)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Color.white.opacity(0.1), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .accessibilityLabel("Duration: \(durationMinutes) minutes")
    }

    var moreOptionsButton: some View {
        Button {
            isTitleFocused = false
            onOpenFullComposer()
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(width: 36, height: 36)
                .background(Color.white.opacity(0.1), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More task options")
        .accessibilityHint("Opens the full Add task sheet")
    }

    var scanButton: some View {
        Button {
            isTitleFocused = false
            onOpenFullComposer()
        } label: {
            Image(systemName: "viewfinder")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk.opacity(0.9))
                .frame(width: 38, height: 38)
                .background(Color.white.opacity(0.1), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Full task details")
    }

    var primaryActionButton: some View {
        Button {
            if hasTitle {
                onSave()
            } else {
                onToggleVoice()
            }
        } label: {
            Image(systemName: hasTitle ? "checkmark" : (isListeningVoice ? "stop.fill" : "waveform"))
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(isListeningVoice ? Color.white : OrbitoaColor.invertedInk)
                .frame(width: 40, height: 40)
                .background(
                    isListeningVoice ? OrbitoaColor.destructive : OrbitoaColor.warmCream,
                    in: Circle()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hasTitle ? "Save task" : (isListeningVoice ? "Stop voice input" : "Speak task"))
    }
}

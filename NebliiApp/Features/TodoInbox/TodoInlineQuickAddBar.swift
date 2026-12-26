import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Inline iOS 26 Liquid Glass quick-add bar matching the reference quick-capture drawer above the keyboard.
struct TodoInlineQuickAddBar: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @FocusState private var isTitleFocused: Bool
    @State private var hasReceivedFocus = false
    @State private var isTransitioningToSheet = false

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
        let content = VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack(alignment: .top, spacing: NebliiSpacing.xs) {
                TextField(
                    "",
                    text: $title,
                    prompt: Text(isListeningVoice ? "Listening…" : "Just one thing")
                        .foregroundStyle(NebliiColor.secondaryInk),
                    axis: .vertical
                )
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(NebliiColor.primaryInk)
                .tint(NebliiColor.warmCream)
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

                dismissButton
            }

            HStack(spacing: NebliiSpacing.xs) {
                listPickerPill
                durationPickerPill
                moreOptionsButton

                Spacer(minLength: NebliiSpacing.xs)

                scanButton
                primaryActionButton
            }
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.top, NebliiSpacing.md)
        .padding(.bottom, NebliiSpacing.sm)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : .clear,
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .padding(.horizontal, NebliiSpacing.xs)
        .padding(.bottom, NebliiSpacing.xs)
        .onAppear {
            isTransitioningToSheet = false
            isTitleFocused = true
        }
        .onChange(of: isTitleFocused) { _, focused in
            if focused {
                hasReceivedFocus = true
            } else if hasReceivedFocus && !isListeningVoice && !isTransitioningToSheet {
                onDismiss()
            }
        }

        #if canImport(UIKit)
        content.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            if hasReceivedFocus && !isListeningVoice && !isTransitioningToSheet {
                onDismiss()
            }
        }
        #else
        content
        #endif
    }
}

private extension TodoInlineQuickAddBar {
    var dismissButton: some View {
        Button {
            isTitleFocused = false
            onDismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(NebliiColor.secondaryInk)
                .frame(width: 28, height: 28)
                .background(NebliiColor.oledElevated, in: Circle())
                .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close quick add")
    }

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
                .foregroundStyle(NebliiColor.primaryInk)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(NebliiColor.oledElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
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
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(NebliiColor.oledElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .accessibilityLabel("Duration: \(durationMinutes) minutes")
    }

    var moreOptionsButton: some View {
        Button {
            isTransitioningToSheet = true
            isTitleFocused = false
            onOpenFullComposer()
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(NebliiColor.primaryInk)
                .frame(width: 36, height: 36)
                .background(NebliiColor.oledElevated, in: Circle())
                .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More task options")
        .accessibilityHint("Opens the full Add task sheet")
    }

    var scanButton: some View {
        Button {
            isTransitioningToSheet = true
            isTitleFocused = false
            onOpenFullComposer()
        } label: {
            Image(systemName: "viewfinder")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(NebliiColor.primaryInk)
                .frame(width: 38, height: 38)
                .background(NebliiColor.oledElevated, in: Circle())
                .overlay(Circle().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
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
                .foregroundStyle(NebliiColor.invertedInk)
                .frame(width: 40, height: 40)
                .background(
                    isListeningVoice ? NebliiColor.destructive : NebliiColor.warmCream,
                    in: Circle()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hasTitle ? "Save task" : (isListeningVoice ? "Stop voice input" : "Speak task"))
    }
}

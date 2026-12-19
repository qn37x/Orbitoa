import SwiftUI

/// Attachment chips and photo/camera picker controls for `AICompanionInputBar`.
struct AICompanionInputBarAttachmentsView: View {
    let attachedImageData: Data?
    let attachedAudioDurationSeconds: Int?
    let onClearImage: (() -> Void)?
    let onClearAudio: (() -> Void)?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: YolloaSpacing.xs) {
                if attachedImageData != nil {
                    attachmentChip(
                        icon: "photo.fill",
                        label: "Photo attached",
                        removeLabel: "Remove attached photo",
                        onClear: onClearImage
                    )
                }
                if let duration = attachedAudioDurationSeconds {
                    attachmentChip(
                        icon: "waveform",
                        label: "Voice note • \(duration)s",
                        removeLabel: "Remove attached audio clip",
                        onClear: onClearAudio
                    )
                }
            }
        }
    }

    private func attachmentChip(
        icon: String,
        label: String,
        removeLabel: String,
        onClear: (() -> Void)?
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(YolloaColor.cosmicLatte)
                .accessibilityHidden(true)

            Text(label)
                .font(YolloaTypography.caption)
                .foregroundStyle(Color.white)

            if let onClear {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(.caption, weight: .semibold))
                        .foregroundStyle(YolloaColor.aiSecondaryInk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(removeLabel)
            }
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .frame(minHeight: 36)
        .background(YolloaColor.aiControlSurface, in: Capsule())
        .overlay(Capsule().strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }
}

/// Photo library / camera trigger pill for the expanded AI Companion composer.
struct AICompanionMediaPickerButton: View {
    let onPickPhoto: (() -> Void)?
    let onCaptureCamera: (() -> Void)?

    var body: some View {
        if let onPickPhoto, let onCaptureCamera {
            Menu {
                Button("Photo Library", systemImage: "photo.on.rectangle") {
                    onPickPhoto()
                }
                Button("Camera", systemImage: "camera") {
                    onCaptureCamera()
                }
            } label: {
                pickerIcon
            }
            .accessibilityLabel("Attach photo")
        } else if let onPickPhoto {
            Button(action: onPickPhoto) {
                pickerIcon
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Attach photo")
        }
    }

    private var pickerIcon: some View {
        Image(systemName: "photo.badge.plus")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(width: 36, height: 36)
            .background(YolloaColor.aiControlSurface, in: Circle())
    }
}

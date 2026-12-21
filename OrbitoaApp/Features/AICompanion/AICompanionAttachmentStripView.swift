import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Horizontal attachment preview strip showing multi-image thumbnails, live recording state, and voice clips.
public struct AICompanionAttachmentStripView: View {
    public let attachedImages: [AttachedImageItem]
    public let isRecordingAudioClip: Bool
    public let audioCountdownSeconds: Int
    public let audioElapsedSeconds: Int?
    public let attachedAudioDurationSeconds: Int?
    public let onRemoveImage: ((UUID) -> Void)?
    public let onClearAudio: (() -> Void)?

    public init(
        attachedImages: [AttachedImageItem] = [],
        isRecordingAudioClip: Bool = false,
        audioCountdownSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds,
        audioElapsedSeconds: Int? = nil,
        attachedAudioDurationSeconds: Int? = nil,
        onRemoveImage: ((UUID) -> Void)? = nil,
        onClearAudio: (() -> Void)? = nil
    ) {
        self.attachedImages = attachedImages
        self.isRecordingAudioClip = isRecordingAudioClip
        self.audioCountdownSeconds = audioCountdownSeconds
        self.audioElapsedSeconds = audioElapsedSeconds
        self.attachedAudioDurationSeconds = attachedAudioDurationSeconds
        self.onRemoveImage = onRemoveImage
        self.onClearAudio = onClearAudio
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.xs) {
                if isRecordingAudioClip {
                    recordingStatusPill
                }

                ForEach(Array(attachedImages.enumerated()), id: \.element.id) { index, item in
                    imageThumbnailTile(item: item, position: index + 1)
                }

                if !isRecordingAudioClip, let duration = attachedAudioDurationSeconds {
                    audioAttachmentPill(duration: duration)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private extension AICompanionAttachmentStripView {
    var recordingDurationText: String {
        if let elapsed = audioElapsedSeconds {
            return GemmaAudioRecorder.formattedDuration(elapsed)
        }
        return "\(audioCountdownSeconds)s"
    }

    var recordingStatusPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(OrbitoaColor.destructive)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)

            Text("Recording • \(recordingDurationText)")
                .font(OrbitoaTypography.caption.monospacedDigit())
                .foregroundStyle(OrbitoaColor.primaryInk)
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .frame(minHeight: 36)
        .background(OrbitoaColor.destructive.opacity(0.24), in: Capsule())
        .overlay(Capsule().strokeBorder(OrbitoaColor.destructive.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Recording voice note, \(recordingDurationText). Tap send to finish and send.")
    }

    func imageThumbnailTile(item: AttachedImageItem, position: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            thumbnailImageView(for: item)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1)
                )

            if let onRemoveImage {
                Button {
                    onRemoveImage(item.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.white, Color.black.opacity(0.72))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: -4)
                .accessibilityLabel("Remove photo \(position)")
                .accessibilityHint("Removes this attached photo from your message")
            }
        }
        .padding(.top, 4)
        .padding(.trailing, 4)
    }

    @ViewBuilder
    func thumbnailImageView(for item: AttachedImageItem) -> some View {
        #if canImport(UIKit)
        if let uiImage = UIImage(data: item.thumbnailData) ?? UIImage(data: item.data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .accessibilityLabel("Attached photo")
        } else {
            placeholderThumbnail
        }
        #else
        placeholderThumbnail
        #endif
    }

    var placeholderThumbnail: some View {
        ZStack {
            OrbitoaColor.oledElevated
            Image(systemName: "photo.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(OrbitoaColor.warmCream)
        }
        .accessibilityLabel("Attached photo")
    }

    func audioAttachmentPill(duration: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "waveform")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(OrbitoaColor.warmCream)
                .accessibilityHidden(true)

            Text("Voice note • \(duration)s")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)

            if let onClearAudio {
                Button(action: onClearAudio) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(.caption, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove attached audio clip")
            }
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .frame(minHeight: 36)
        .background(OrbitoaColor.oledElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1))
    }
}

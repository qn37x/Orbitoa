import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Horizontal attachment preview strip showing multi-image thumbnails for Neblii's multimodal composer.
public struct AICompanionAttachmentStripView: View {
    public let attachedImages: [AttachedImageItem]
    public let onRemoveImage: ((UUID) -> Void)?

    public init(
        attachedImages: [AttachedImageItem] = [],
        onRemoveImage: ((UUID) -> Void)? = nil
    ) {
        self.attachedImages = attachedImages
        self.onRemoveImage = onRemoveImage
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                ForEach(Array(attachedImages.enumerated()), id: \.element.id) { index, item in
                    imageThumbnailTile(item: item, position: index + 1)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private extension AICompanionAttachmentStripView {
    func imageThumbnailTile(item: AttachedImageItem, position: Int) -> some View {
        ZStack(alignment: .topTrailing) {
            thumbnailImageView(for: item)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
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
            NebliiColor.oledElevated
            Image(systemName: "photo.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(NebliiColor.warmCream)
        }
        .accessibilityLabel("Attached photo")
    }
}

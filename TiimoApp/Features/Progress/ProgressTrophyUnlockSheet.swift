import SwiftUI

/// Editorial trophy unlock celebration sheet featuring `SlideToUnlockBar` for ready milestones.
public struct ProgressTrophyUnlockSheet: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var didSlideUnlock = false

    public let trophy: TrophyRecord
    public let isUnlockReady: Bool
    public let effectiveProgressCount: Int
    public let onUnlock: () -> Void
    public let onDismiss: () -> Void

    public init(
        trophy: TrophyRecord,
        isUnlockReady: Bool = true,
        effectiveProgressCount: Int? = nil,
        onUnlock: @escaping () -> Void,
        onDismiss: @escaping () -> Void = {}
    ) {
        self.trophy = trophy
        self.isUnlockReady = isUnlockReady
        self.effectiveProgressCount = max(0, effectiveProgressCount ?? trophy.progressCount)
        self.onUnlock = onUnlock
        self.onDismiss = onDismiss
    }

    private var isUnlockedVisual: Bool {
        trophy.isUnlocked || didSlideUnlock
    }

    private var requirement: Int {
        max(1, trophy.kind.unlockRequirement)
    }

    private var progressFraction: Double {
        if isUnlockedVisual {
            return 1.0
        }
        return min(max(Double(effectiveProgressCount) / Double(requirement), 0.0), 1.0)
    }

    private var editorialTitle: String {
        trophy.kind == .ignition ? "Ignition" : trophy.kind.title
    }

    private var eyebrowTitle: String {
        if isUnlockedVisual {
            return "TROPHY UNLOCKED"
        }
        if isUnlockReady {
            return "READY TO UNLOCK?"
        }
        return "MILESTONE IN PROGRESS"
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                sheetContent
            }
            .background(TiimoColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    closeButton
                }
            }
        }
    }

    private var sheetContent: some View {
        VStack(spacing: TiimoSpacing.xl) {
            Spacer(minLength: TiimoSpacing.sm)

            Text(eyebrowTitle)
                .font(TiimoTypography.sectionPill)
                .tracking(1.1)
                .foregroundStyle(
                    isUnlockedVisual || isUnlockReady
                        ? TiimoColor.periwinkleAccent
                        : TiimoColor.secondaryInk
                )
                .padding(.horizontal, TiimoSpacing.md)
                .padding(.vertical, TiimoSpacing.xs)
                .background(TiimoColor.lavenderSurface, in: Capsule())

            ProgressTrophyOrbView(
                kind: trophy.kind,
                isUnlocked: isUnlockedVisual,
                isUnlockReady: isUnlockReady && !isUnlockedVisual,
                progressFraction: progressFraction,
                size: 164
            )
            .scaleEffect(didSlideUnlock && !reduceMotion ? 1.06 : 1.0)

            titleSection
            progressCard

            Spacer(minLength: TiimoSpacing.sm)

            bottomActionArea
        }
        .padding(TiimoSpacing.lg)
        .frame(maxWidth: .infinity)
    }

    private var titleSection: some View {
        VStack(spacing: TiimoSpacing.xs) {
            Text(editorialTitle)
                .font(TiimoTypography.displayTitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .multilineTextAlignment(.center)

            if trophy.kind == .ignition {
                Text("\(trophy.kind.title) • \(trophy.kind.subtitle)")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .multilineTextAlignment(.center)
            } else {
                Text(trophy.kind.subtitle)
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, TiimoSpacing.lg)
    }

    private var closeButton: some View {
        Button {
            onDismiss()
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(TiimoColor.primaryInk)
                .frame(width: 44, height: 44)
                .background(TiimoColor.elevatedSurface, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close trophy details")
    }

    private var progressCard: some View {
        let clampedCount = isUnlockedVisual ? requirement : min(effectiveProgressCount, requirement)
        return VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            HStack {
                Text("Milestone progress")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                Spacer()
                Text("\(clampedCount) of \(requirement)")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(TiimoColor.primaryInk)
            }

            TiimoProgressTrack(progress: progressFraction)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    @ViewBuilder
    private var bottomActionArea: some View {
        if isUnlockedVisual {
            VStack(spacing: TiimoSpacing.md) {
                if let unlockedAt = trophy.unlockedAt {
                    Text("Unlocked \(unlockedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.success)
                } else {
                    Text("Unlocked and added to your collection")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.success)
                }

                TiimoSecondaryButton(title: "Done") {
                    onDismiss()
                    dismiss()
                }
            }
        } else if isUnlockReady {
            SlideToUnlockBar(title: "Slide to unlock") {
                if reduceMotion {
                    didSlideUnlock = true
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                        didSlideUnlock = true
                    }
                }
                onUnlock()
            }
        } else {
            let remaining = max(1, requirement - effectiveProgressCount)
            VStack(spacing: TiimoSpacing.md) {
                Text("Complete \(remaining) more step\(remaining == 1 ? "" : "s") to unlock this orb.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .multilineTextAlignment(.center)

                TiimoSecondaryButton(title: "Keep going") {
                    onDismiss()
                    dismiss()
                }
            }
        }
    }
}

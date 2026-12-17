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
            .background(YolloaColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    closeButton
                }
            }
        }
    }

    private var sheetContent: some View {
        VStack(spacing: YolloaSpacing.xl) {
            Spacer(minLength: YolloaSpacing.sm)

            Text(eyebrowTitle)
                .font(YolloaTypography.sectionPill)
                .tracking(1.1)
                .foregroundStyle(
                    isUnlockedVisual || isUnlockReady
                        ? YolloaColor.periwinkleAccent
                        : YolloaColor.secondaryInk
                )
                .padding(.horizontal, YolloaSpacing.md)
                .padding(.vertical, YolloaSpacing.xs)
                .background(YolloaColor.lavenderSurface, in: Capsule())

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

            Spacer(minLength: YolloaSpacing.sm)

            bottomActionArea
        }
        .padding(YolloaSpacing.lg)
        .frame(maxWidth: .infinity)
    }

    private var titleSection: some View {
        VStack(spacing: YolloaSpacing.xs) {
            Text(editorialTitle)
                .font(YolloaTypography.displayTitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .multilineTextAlignment(.center)

            if trophy.kind == .ignition {
                Text("\(trophy.kind.title) • \(trophy.kind.subtitle)")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .multilineTextAlignment(.center)
            } else {
                Text(trophy.kind.subtitle)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, YolloaSpacing.lg)
    }

    private var closeButton: some View {
        Button {
            onDismiss()
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(YolloaColor.primaryInk)
                .frame(width: 44, height: 44)
                .background(YolloaColor.elevatedSurface, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close trophy details")
    }

    private var progressCard: some View {
        let clampedCount = isUnlockedVisual ? requirement : min(effectiveProgressCount, requirement)
        return VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            HStack {
                Text("Milestone progress")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                Spacer()
                Text("\(clampedCount) of \(requirement)")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(YolloaColor.primaryInk)
            }

            YolloaProgressTrack(progress: progressFraction)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    @ViewBuilder
    private var bottomActionArea: some View {
        if isUnlockedVisual {
            VStack(spacing: YolloaSpacing.md) {
                if let unlockedAt = trophy.unlockedAt {
                    Text("Unlocked \(unlockedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.success)
                } else {
                    Text("Unlocked and added to your collection")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.success)
                }

                YolloaSecondaryButton(title: "Done") {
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
            VStack(spacing: YolloaSpacing.md) {
                Text("Complete \(remaining) more step\(remaining == 1 ? "" : "s") to unlock this orb.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                YolloaSecondaryButton(title: "Keep going") {
                    onDismiss()
                    dismiss()
                }
            }
        }
    }
}

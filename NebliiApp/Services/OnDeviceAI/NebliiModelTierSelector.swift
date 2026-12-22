#if canImport(Darwin)
import Darwin
#endif
import Foundation

/// On-device model tier selected automatically from device RAM and safe memory headroom.
public enum NebliiModelTier: String, Equatable, CaseIterable, Sendable {
    case compact2B
    case pro4B

    /// Active MLX model descriptor resolved from `NebliiModelRegistry.activeProfile`.
    public var descriptor: NebliiModelDescriptor {
        NebliiModelRegistry.descriptor(for: self)
    }

    /// Canonical Hugging Face repository identifier for the active model tier.
    public var huggingFaceRepo: String {
        descriptor.huggingFaceRepo
    }

    /// Isolated local subdirectory name inside `NebliiModels` for this model descriptor.
    public var localDirectoryName: String {
        descriptor.localDirectoryName
    }

    /// Primary weights artifact filename used for resumable transfer and validation.
    public var weightsFileName: String {
        descriptor.weightsFileName
    }

    /// Resume data filename paired with this tier and active model.
    public var resumeFileName: String {
        "\(localDirectoryName).resume"
    }

    /// Approximate download footprint in bytes for progress and storage UI.
    public var expectedApproximateBytes: Int64 {
        descriptor.expectedApproximateBytes
    }

    /// Human-readable download size shown in setup UI without exposing model internals.
    public var approximateSizeLabel: String {
        descriptor.approximateSizeLabel
    }

    /// User-facing mode label displayed in Neblii UI (never exposes internal model names).
    public var userFacingModeLabel: String {
        switch self {
        case .compact2B:
            return "Standard mode"
        case .pro4B:
            return "Advanced mode"
        }
    }

    /// Direct Hugging Face download URL for the tier's primary weights file.
    public var downloadURL: URL {
        descriptor.downloadURL
    }
}

/// Selects between `.compact2B` (default) and `.pro4B` (> 8 GiB RAM with >= 3.5 GiB available headroom).
public struct NebliiModelTierSelector: Sendable {
    public static let proPhysicalMemoryThresholdBytes: UInt64 = 8 * 1024 * 1024 * 1024
    public static let proMinimumAvailableMemoryBytes: UInt64 = 3_758_096_384 // 3.5 GiB

    public init() {}

    /// Selects `.pro4B` only when physical RAM exceeds 8 GiB AND available process headroom is >= 3.5 GiB.
    /// Falls back safely to `.compact2B` to prevent Jetsam termination (e.g. sideloaded builds without
    /// `increased-memory-limit`).
    public static func selectTier(
        physicalMemoryBytes: UInt64,
        availableMemoryBytes: UInt64?
    ) -> NebliiModelTier {
        guard physicalMemoryBytes > proPhysicalMemoryThresholdBytes else {
            return .compact2B
        }
        guard let availableMemoryBytes,
              availableMemoryBytes >= proMinimumAvailableMemoryBytes else {
            return .compact2B
        }
        return .pro4B
    }

    /// Probes current process memory headroom via `os_proc_available_memory()` on Apple platforms.
    public static func currentAvailableMemoryBytes() -> UInt64? {
        #if canImport(Darwin) && os(iOS)
        let available = os_proc_available_memory()
        return available > 0 ? UInt64(available) : nil
        #else
        return nil
        #endif
    }

    /// Resolves the appropriate tier for the current device at runtime.
    public static func selectCurrentTier() -> NebliiModelTier {
        selectTier(
            physicalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            availableMemoryBytes: currentAvailableMemoryBytes()
        )
    }
}

#if canImport(Darwin)
import Darwin
#endif
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// On-device model tier selected dynamically from hardware memory headroom and thermal state.
public enum LiviiModelTier: String, Equatable, CaseIterable, Sendable {
    case compact2B
    case balanced4B

    /// Active MLX model descriptor resolved from `LiviiModelRegistry.activeProfile`.
    public var descriptor: LiviiModelDescriptor {
        LiviiModelRegistry.descriptor(for: self)
    }

    /// Canonical Hugging Face repository identifier for the active model tier.
    public var huggingFaceRepo: String {
        descriptor.huggingFaceRepo
    }

    /// Isolated local subdirectory name inside `LiviiModels` for this model descriptor.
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

    /// User-facing mode label displayed in Livii UI (never exposes internal model names).
    public var userFacingModeLabel: String {
        switch self {
        case .compact2B:
            return "Standard mode"
        case .balanced4B:
            return "Advanced mode"
        }
    }

    /// Direct Hugging Face download URL for the tier's primary weights file.
    public var downloadURL: URL {
        descriptor.downloadURL
    }

    /// Optional verified SHA-256 hex digest for the tier's primary weights file.
    public var expectedSHA256: String? {
        descriptor.expectedSHA256
    }
}

/// Immutable runtime snapshot of hardware identity, physical RAM, Jetsam headroom, and thermal state.
public struct DeviceMemorySnapshot: Equatable, Sendable {
    public static let bytesPerGiB: Double = 1024 * 1024 * 1024

    public let hardwareIdentifier: String
    public let physicalMemoryBytes: UInt64
    public let availableMemoryBytes: UInt64?
    public let thermalState: ProcessInfo.ThermalState

    public init(
        hardwareIdentifier: String,
        physicalMemoryBytes: UInt64,
        availableMemoryBytes: UInt64?,
        thermalState: ProcessInfo.ThermalState
    ) {
        self.hardwareIdentifier = hardwareIdentifier
        self.physicalMemoryBytes = physicalMemoryBytes
        self.availableMemoryBytes = availableMemoryBytes
        self.thermalState = thermalState
    }

    /// Physical device memory expressed in GiB.
    public var physicalMemoryGiB: Double {
        Double(physicalMemoryBytes) / Self.bytesPerGiB
    }

    /// Available process memory headroom expressed in GiB when reported by iOS.
    public var availableMemoryGiB: Double? {
        availableMemoryBytes.map { Double($0) / Self.bytesPerGiB }
    }

    /// Captures a live snapshot from the current device and process state.
    public static func current() -> DeviceMemorySnapshot {
        DeviceMemorySnapshot(
            hardwareIdentifier: currentHardwareIdentifier(),
            physicalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            availableMemoryBytes: currentAvailableMemoryBytes(),
            thermalState: ProcessInfo.processInfo.thermalState
        )
    }

    /// Reads `hw.machine` via `sysctlbyname` (e.g., `"iPhone17,1"`).
    public static func currentHardwareIdentifier() -> String {
        #if canImport(Darwin)
        var size: Int = 0
        guard sysctlbyname("hw.machine", nil, &size, nil, 0) == 0, size > 0 else {
            return "unknown"
        }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &buffer, &size, nil, 0) == 0 else {
            return "unknown"
        }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let decoded = (String(bytes: bytes, encoding: .utf8) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return decoded.isEmpty ? "unknown" : decoded
        #else
        return "unknown"
        #endif
    }

    /// Probes remaining process memory headroom via `os_proc_available_memory()` on iOS.
    public static func currentAvailableMemoryBytes() -> UInt64? {
        #if canImport(Darwin) && os(iOS)
        let available = os_proc_available_memory()
        return available > 0 ? UInt64(available) : nil
        #else
        return nil
        #endif
    }
}

/// Resolved MLX model tier, Metal GPU cache limit, token cap, vision edge cap, and cache-clearing policy.
public struct LiviiMemoryBudget: Equatable, Sendable {
    public let snapshot: DeviceMemorySnapshot
    public let recommendedTier: LiviiModelTier
    public let metalCacheLimitBytes: Int
    public let maxTokens: Int
    public let maxImageLongEdge: Double
    public let clearCacheAfterEachTurn: Bool

    public init(
        snapshot: DeviceMemorySnapshot,
        recommendedTier: LiviiModelTier,
        metalCacheLimitBytes: Int,
        maxTokens: Int,
        maxImageLongEdge: Double,
        clearCacheAfterEachTurn: Bool
    ) {
        self.snapshot = snapshot
        self.recommendedTier = recommendedTier
        self.metalCacheLimitBytes = metalCacheLimitBytes
        self.maxTokens = maxTokens
        self.maxImageLongEdge = maxImageLongEdge
        self.clearCacheAfterEachTurn = clearCacheAfterEachTurn
    }

    /// Metal cache limit expressed in MiB.
    public var metalCacheLimitMB: Int {
        metalCacheLimitBytes / DeviceMemoryPolicy.bytesPerMiB
    }

    /// Whether the process currently exhibits headroom consistent with `increased-memory-limit`.
    public var hasIncreasedMemoryHeadroom: Bool {
        (snapshot.availableMemoryGiB ?? 0) >= DeviceMemoryPolicy.balanced4BMinimumAvailableMemoryGiB
    }
}

/// Pure, hardware-independent policy resolving MLX model tier and resource limits from a `DeviceMemorySnapshot`.
public enum DeviceMemoryPolicy: Sendable {
    public static let bytesPerMiB: Int = 1024 * 1024
    public static let balanced4BMinimumPhysicalMemoryGiB: Double = 7.5
    public static let balanced4BMinimumAvailableMemoryGiB: Double = 4.2
    public static let highRAMBaseCacheThresholdGiB: Double = 11.0
    public static let compactMidCacheMinimumAvailableMemoryGiB: Double = 2.8

    /// Resolves the model tier and MLX memory/thermal limits for the supplied snapshot.
    public static func resolve(snapshot: DeviceMemorySnapshot) -> LiviiMemoryBudget {
        let availableGiB = snapshot.availableMemoryGiB ?? 0
        let canUseBalanced4B = snapshot.physicalMemoryGiB >= balanced4BMinimumPhysicalMemoryGiB
            && availableGiB >= balanced4BMinimumAvailableMemoryGiB
            && snapshot.thermalState != .critical
        let recommendedTier: LiviiModelTier = canUseBalanced4B ? .balanced4B : .compact2B

        let baseCacheMB: Int
        if recommendedTier == .balanced4B || snapshot.physicalMemoryGiB >= highRAMBaseCacheThresholdGiB {
            baseCacheMB = 32
        } else if availableGiB >= compactMidCacheMinimumAvailableMemoryGiB {
            baseCacheMB = 24
        } else {
            baseCacheMB = 16
        }

        switch snapshot.thermalState {
        case .nominal:
            return LiviiMemoryBudget(
                snapshot: snapshot,
                recommendedTier: recommendedTier,
                metalCacheLimitBytes: baseCacheMB * bytesPerMiB,
                maxTokens: recommendedTier == .balanced4B ? 1024 : 768,
                maxImageLongEdge: 768,
                clearCacheAfterEachTurn: false
            )
        case .fair:
            return LiviiMemoryBudget(
                snapshot: snapshot,
                recommendedTier: recommendedTier,
                metalCacheLimitBytes: min(baseCacheMB, 24) * bytesPerMiB,
                maxTokens: 640,
                maxImageLongEdge: 640,
                clearCacheAfterEachTurn: false
            )
        case .serious:
            return LiviiMemoryBudget(
                snapshot: snapshot,
                recommendedTier: recommendedTier,
                metalCacheLimitBytes: 16 * bytesPerMiB,
                maxTokens: 384,
                maxImageLongEdge: 512,
                clearCacheAfterEachTurn: true
            )
        case .critical:
            return LiviiMemoryBudget(
                snapshot: snapshot,
                recommendedTier: recommendedTier,
                metalCacheLimitBytes: 8 * bytesPerMiB,
                maxTokens: 256,
                maxImageLongEdge: 384,
                clearCacheAfterEachTurn: true
            )
        @unknown default:
            return LiviiMemoryBudget(
                snapshot: snapshot,
                recommendedTier: recommendedTier,
                metalCacheLimitBytes: 16 * bytesPerMiB,
                maxTokens: 384,
                maxImageLongEdge: 512,
                clearCacheAfterEachTurn: true
            )
        }
    }

    /// Resolves the active budget from the current device snapshot.
    public static func currentBudget() -> LiviiMemoryBudget {
        resolve(snapshot: .current())
    }
}

final class MemoryWarningObserverBox: @unchecked Sendable {
    private let lock = NSLock()
    private var token: NSObjectProtocol?

    init() {}

    func startObserving(_ onWarning: @escaping @Sendable () -> Void) {
        #if canImport(UIKit)
        let created = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil
        ) { _ in onWarning() }
        let previous = lock.withLock { let existing = token; token = created; return existing }
        if let previous { NotificationCenter.default.removeObserver(previous) }
        #else
        _ = onWarning
        #endif
    }

    func invalidate() {
        let removed = lock.withLock { let existing = token; token = nil; return existing }
        if let removed { NotificationCenter.default.removeObserver(removed) }
    }

    deinit { invalidate() }
}

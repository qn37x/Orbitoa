import Foundation

/// Facade over `DeviceMemoryPolicy` selecting between `.compact2B` and `.balanced4B`.
public struct LiviiModelTierSelector: Sendable {
    public static let balancedPhysicalMemoryThresholdBytes: UInt64 = UInt64(
        DeviceMemoryPolicy.balanced4BMinimumPhysicalMemoryGiB * DeviceMemorySnapshot.bytesPerGiB
    )
    public static let balancedMinimumAvailableMemoryBytes: UInt64 = UInt64(
        DeviceMemoryPolicy.balanced4BMinimumAvailableMemoryGiB * DeviceMemorySnapshot.bytesPerGiB
    )

    public init() {}

    /// Selects `.balanced4B` only when physical RAM >= 7.5 GiB, available process headroom >= 4.2 GiB,
    /// and thermal state is not `.critical`; otherwise falls back safely to `.compact2B`.
    public static func selectTier(
        physicalMemoryBytes: UInt64,
        availableMemoryBytes: UInt64?,
        thermalState: ProcessInfo.ThermalState = .nominal
    ) -> LiviiModelTier {
        let snapshot = DeviceMemorySnapshot(
            hardwareIdentifier: "unknown",
            physicalMemoryBytes: physicalMemoryBytes,
            availableMemoryBytes: availableMemoryBytes,
            thermalState: thermalState
        )
        return DeviceMemoryPolicy.resolve(snapshot: snapshot).recommendedTier
    }

    /// Probes current process memory headroom via `os_proc_available_memory()` on Apple platforms.
    public static func currentAvailableMemoryBytes() -> UInt64? {
        DeviceMemorySnapshot.currentAvailableMemoryBytes()
    }

    /// Resolves the appropriate tier for the current device at runtime.
    public static func selectCurrentTier() -> LiviiModelTier {
        DeviceMemoryPolicy.currentBudget().recommendedTier
    }
}

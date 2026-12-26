import Foundation
import Observation
import SwiftData

/// Identifiable processed image attachment ready for composer preview and multimodal inference.
public struct AttachedImageItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let data: Data
    public let thumbnailData: Data
    public let width: Int
    public let height: Int

    public init(
        id: UUID = UUID(),
        data: Data,
        thumbnailData: Data? = nil,
        width: Int = 0,
        height: Int = 0
    ) {
        self.id = id
        self.data = data
        self.thumbnailData = thumbnailData ?? data
        self.width = width
        self.height = height
    }
}

/// Thread-safe handle cancelling any active image preprocessing task upon replacement or deallocation.
private final class ImageProcessingTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<([AttachedImageItem], String?), Never>?

    func replace(with newTask: Task<([AttachedImageItem], String?), Never>?) {
        lock.withLock {
            task?.cancel()
            task = newTask
        }
    }

    func clear(ifCurrent finished: Task<([AttachedImageItem], String?), Never>) {
        lock.withLock {
            if task == finished { task = nil }
        }
    }

    deinit {
        lock.withLock {
            task?.cancel()
            task = nil
        }
    }
}

/// Main-actor service coordinating Neblii's on-device model downloads, image attachments, and tool-enabled inference.
@Observable
@MainActor
public final class NebliiCompanionService {
    public static let maxAttachedImages = 12
    private static let thumbnailConfig = NebliiImagePreprocessingConfig(maxDimension: 180, jpegQuality: 0.72)

    public let downloadManager: NebliiModelDownloadManager
    public let engine: NebliiPlannerEngine
    public let deviceCapabilities: NebliiDeviceCapabilities

    public private(set) var attachedImages: [AttachedImageItem] = []
    public private(set) var mediaErrorMessage: String?
    public private(set) var isProcessingImage = false

    @ObservationIgnored private let imageProcessingTaskBox = ImageProcessingTaskBox()

    public var isModelReady: Bool {
        downloadManager.state.isReady
    }

    public var ramWarningMessage: String? {
        deviceCapabilities.ramWarningMessage
    }

    public var userFacingModeLabel: String {
        deviceCapabilities.userFacingModeLabel
    }

    public var approximateDownloadSizeLabel: String {
        downloadManager.tier.approximateSizeLabel
    }

    public var hasPendingMedia: Bool {
        !attachedImages.isEmpty
    }

    public var remainingImageCapacity: Int {
        max(0, Self.maxAttachedImages - attachedImages.count)
    }

    public init(
        downloadManager: NebliiModelDownloadManager? = nil,
        engine: NebliiPlannerEngine? = nil,
        deviceCapabilities: NebliiDeviceCapabilities = .current
    ) {
        self.downloadManager = downloadManager ?? .shared
        self.deviceCapabilities = deviceCapabilities
        if let engine {
            self.engine = engine
        } else if deviceCapabilities == .current {
            self.engine = NebliiPlannerEngine.shared
        } else {
            self.engine = NebliiPlannerEngine(capabilities: deviceCapabilities)
        }
    }

    /// Downscales and JPEG-encodes one raw image off the main actor, appending it up to `maxAttachedImages`.
    public func attachImage(
        rawData: Data,
        config: NebliiImagePreprocessingConfig = .defaultConfig
    ) async {
        await attachImages([rawData], config: config)
    }

    /// Downscales and JPEG-encodes multiple raw images off the main actor, appending up to `maxAttachedImages`.
    public func attachImages(
        _ rawImages: [Data],
        config: NebliiImagePreprocessingConfig = .defaultConfig
    ) async {
        guard !rawImages.isEmpty else { return }
        let availableSlots = remainingImageCapacity
        guard availableSlots > 0 else {
            mediaErrorMessage = "You can attach up to \(Self.maxAttachedImages) photos per message."
            return
        }

        imageProcessingTaskBox.replace(with: nil)
        let batch = Array(rawImages.prefix(availableSlots))
        let thumbConfig = Self.thumbnailConfig
        isProcessingImage = true
        mediaErrorMessage = nil

        let task = Task.detached(priority: .userInitiated) {
            var items: [AttachedImageItem] = []
            items.reserveCapacity(batch.count)
            var firstError: String?
            for rawData in batch {
                if Task.isCancelled { break }
                do {
                    let processed = try NebliiImagePreprocessor.prepareImageData(rawData, config: config)
                    let thumb = try? NebliiImagePreprocessor.prepareImageData(rawData, config: thumbConfig)
                    items.append(
                        AttachedImageItem(
                            data: processed.data,
                            thumbnailData: thumb?.data ?? processed.data,
                            width: processed.width,
                            height: processed.height
                        )
                    )
                } catch {
                    if firstError == nil {
                        firstError = error.localizedDescription
                    }
                }
            }
            return (items, firstError)
        }
        imageProcessingTaskBox.replace(with: task)
        let result = await task.value
        isProcessingImage = false
        imageProcessingTaskBox.clear(ifCurrent: task)

        if !result.0.isEmpty {
            let slotsNow = remainingImageCapacity
            if slotsNow > 0 {
                attachedImages.append(contentsOf: result.0.prefix(slotsNow))
            }
        }
        if let errorMessage = result.1, result.0.isEmpty {
            mediaErrorMessage = errorMessage
        }
    }

    /// Removes a single attached image by its stable identifier.
    public func removeAttachedImage(id: UUID) {
        attachedImages.removeAll { $0.id == id }
    }

    /// Removes all pending image attachments from the composer and cancels any in-flight decode.
    public func clearAttachedImages() {
        imageProcessingTaskBox.replace(with: nil)
        isProcessingImage = false
        attachedImages = []
    }

    /// Dismisses any transient media error banner.
    public func clearMediaError() {
        mediaErrorMessage = nil
    }

    /// Clears all pending image attachments and transient media errors.
    public func clearPendingMedia() {
        imageProcessingTaskBox.replace(with: nil)
        isProcessingImage = false
        attachedImages = []
        mediaErrorMessage = nil
    }

    /// Sends pending (or pre-snapshotted) images and text to `NebliiPlannerEngine`, clearing pills immediately.
    public func sendTurn(
        text: String,
        modelContext: ModelContext,
        sharedDefaults: NebliiSharedDefaults,
        calendar: Calendar = .current,
        referenceDate: Date = Date(),
        imagesOverride: [Data]? = nil,
        enableThinking: Bool? = nil,
        mode: NebliiInteractionMode? = nil
    ) async throws -> NebliiInferenceResponse {
        guard let modelURL = downloadManager.state.modelURL else {
            let expectedPath = (try? ModelStorageLocator.modelFileURL(tier: downloadManager.tier).path)
                ?? NebliiModelSpec.modelFileName(for: downloadManager.tier)
            throw NebliiPlannerEngineError.modelFileMissing(expectedPath)
        }

        let images = imagesOverride ?? attachedImages.map(\.data)
        clearPendingMedia()

        let request = NebliiMultimodalRequest(
            text: text,
            images: images
        )

        let store = SwiftDataNebliiTaskStore(
            modelContext: modelContext,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
            nowProvider: { referenceDate }
        )

        let resolvedMode: NebliiInteractionMode
        if let mode {
            resolvedMode = mode
        } else {
            let shouldThink = enableThinking ?? NebliiThinkingModeDetector.shouldEnableThinking(
                text: text, userRequestedDeepPlan: false
            )
            resolvedMode = shouldThink ? .strategicPlan : .quickTask
        }
        let shouldThink = resolvedMode.enablesThinking
        do {
            return try await engine.send(
                request, modelURL: modelURL, taskStore: store, mode: resolvedMode
            )
        } catch let engineError as NebliiPlannerEngineError {
            if !store.createdTasks.isEmpty || !store.proposedPlans.isEmpty || !store.proposedWorkspacePlans.isEmpty {
                clearPendingMedia()
                let reply: String
                if !store.proposedWorkspacePlans.isEmpty {
                    reply = NebliiInferenceResponse.workspaceChangesConfirmationText(
                        for: store.proposedWorkspacePlans, userRequestText: text
                    )
                } else if !store.proposedPlans.isEmpty {
                    reply = NebliiInferenceResponse.planPreviewConfirmationText(for: store.proposedPlans, userRequestText: text)
                } else {
                    reply = NebliiInferenceResponse.positiveConfirmationText(for: store.createdTasks, userRequestText: text)
                }
                return NebliiInferenceResponse(
                    replyText: reply,
                    createdTasks: store.createdTasks,
                    proposedPlans: store.proposedPlans,
                    proposedWorkspacePlans: store.proposedWorkspacePlans,
                    usedThinkingMode: shouldThink
                )
            }
            switch engineError {
            case .modelFileCorrupted, .modelFileMissing:
                downloadManager.invalidateCorruptedModel()
            case .emptyRequest, .runtimeUnavailable, .initializationFailed,
                 .inferenceTimeout, .tokenLimitReached, .emptyResponse,
                 .metalBackendFailed, .memoryPressure, .thermalThrottle,
                 .sessionResetFailed, .inferenceFailed:
                break
            }
            throw engineError
        } catch {
            throw error
        }
    }

    /// Resets the on-device conversation history and clears pending image attachments.
    public func resetConversation() async {
        clearPendingMedia()
        do {
            try await engine.resetConversation()
        } catch NebliiPlannerEngineError.runtimeUnavailable {
            // No active model session loaded yet; clearing pending media is sufficient.
        } catch {
            NebliiLog.error(
                category: "NebliiCompanionService",
                "Failed resetting on-device conversation: \(error.localizedDescription)"
            )
            mediaErrorMessage = error.localizedDescription
        }
    }

    /// Releases native runtime session handles to reclaim memory.
    public func releaseEngineSession() async {
        await engine.releaseSession()
    }
}

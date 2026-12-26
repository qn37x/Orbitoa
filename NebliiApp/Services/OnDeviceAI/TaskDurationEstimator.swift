import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// Lightweight snapshot of a completed task's estimated vs. actual duration.
public struct TaskDurationSample: Equatable, Sendable {
    public let title: String
    public let estimatedMinutes: Int
    public let actualMinutes: Int
    public let listID: UUID?
    public let categoryName: String?
    public let completedAt: Date

    public init(
        title: String,
        estimatedMinutes: Int,
        actualMinutes: Int,
        listID: UUID? = nil,
        categoryName: String? = nil,
        completedAt: Date = Date()
    ) {
        self.title = title
        self.estimatedMinutes = max(1, estimatedMinutes)
        self.actualMinutes = max(1, actualMinutes)
        self.listID = listID
        self.categoryName = categoryName
        self.completedAt = completedAt
    }

    /// Creates a validated sample from a `NebliiTask`, rejecting missing or extreme outlier durations.
    public init?(task: NebliiTask) {
        guard let actual = task.actualDurationMinutes, actual >= 1 else {
            return nil
        }
        let estimated = max(1, task.durationMinutes)
        let minReasonable = max(1, estimated / 4)
        let maxReasonable = max(estimated * 3, 240)
        guard actual >= minReasonable && actual <= maxReasonable else {
            return nil
        }
        self.title = task.title
        self.estimatedMinutes = estimated
        self.actualMinutes = actual
        self.listID = task.listID
        self.categoryName = task.categoryName
        self.completedAt = task.completedAt ?? task.createdAt
    }

    public var ratio: Double {
        Double(actualMinutes) / Double(max(1, estimatedMinutes))
    }
}

/// Source strategy that produced a `TaskDurationEstimate`.
public enum TaskDurationEstimateSource: String, Equatable, Sendable {
    case similarHistory
    case categoryCalibration
}

/// Result returned by `TaskDurationEstimator` for UI suggestions and MLX prompt anchoring.
public struct TaskDurationEstimate: Equatable, Sendable {
    public let suggestedMinutes: Int
    public let confidence: Double
    public let matchedSampleCount: Int
    public let source: TaskDurationEstimateSource
    public let calibrationMultiplier: Double
    public let matchedExamples: [TaskDurationSample]

    public var summaryLabel: String {
        switch source {
        case .similarHistory:
            let noun = matchedSampleCount == 1 ? "similar task" : "similar tasks"
            return "based on \(matchedSampleCount) \(noun)"
        case .categoryCalibration:
            return "calibrated for your pace"
        }
    }
}

/// Offline, zero-GPU hybrid task duration estimator using weighted k-NN similarity and personal pace calibration.
public enum TaskDurationEstimator: Sendable {
    private static let stopWords: Set<String> = [
        "a", "an", "and", "at", "by", "for", "from", "in", "into", "my",
        "of", "on", "or", "the", "to", "with", "el", "la", "los", "las",
        "de", "del", "en", "para", "por", "un", "una", "y"
    ]

    /// Computes a calibrated duration estimate from completed `NebliiTask` history.
    public static func estimate(
        forTitle title: String,
        listID: UUID? = nil,
        categoryName: String? = nil,
        baseEstimateMinutes: Int = 30,
        from tasks: [NebliiTask],
        referenceDate: Date = Date()
    ) -> TaskDurationEstimate? {
        let samples = tasks.compactMap(TaskDurationSample.init(task:))
        return estimate(
            forTitle: title,
            listID: listID,
            categoryName: categoryName,
            baseEstimateMinutes: baseEstimateMinutes,
            samples: samples,
            referenceDate: referenceDate
        )
    }

    /// Computes a calibrated duration estimate from pre-extracted `TaskDurationSample` records.
    public static func estimate(
        forTitle title: String,
        listID: UUID? = nil,
        categoryName: String? = nil,
        baseEstimateMinutes: Int = 30,
        samples: [TaskDurationSample],
        referenceDate: Date = Date()
    ) -> TaskDurationEstimate? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3, !samples.isEmpty else {
            return nil
        }

        let queryTokens = normalizedTokens(from: trimmed)
        let normalizedCategory = normalizeCategory(categoryName)

        let scored: [ScoredDurationSample] = samples.compactMap { sample in
            let sim = similarityScore(
                queryTitle: trimmed,
                queryTokens: queryTokens,
                queryListID: listID,
                queryCategory: normalizedCategory,
                sample: sample
            )
            guard sim >= 0.35 else { return nil }
            let weight = sim * recencyWeight(completedAt: sample.completedAt, referenceDate: referenceDate)
            return ScoredDurationSample(sample: sample, similarity: sim, weight: weight)
        }
        .sorted { lhs, rhs in
            if lhs.similarity != rhs.similarity { return lhs.similarity > rhs.similarity }
            return lhs.sample.completedAt > rhs.sample.completedAt
        }

        let topMatches = Array(scored.prefix(5))
        let topSim = topMatches.first?.similarity ?? 0
        if topMatches.count >= 3 || (topMatches.count >= 2 && topSim >= 0.72) {
            let medianMinutes = weightedMedian(
                values: topMatches.map { (Double($0.sample.actualMinutes), $0.weight) }
            )
            let snapped = snapDuration(medianMinutes)
            let avgSim = topMatches.reduce(0.0) { $0 + $1.similarity } / Double(topMatches.count)
            return TaskDurationEstimate(
                suggestedMinutes: snapped,
                confidence: min(1.0, avgSim),
                matchedSampleCount: topMatches.count,
                source: .similarHistory,
                calibrationMultiplier: 1.0,
                matchedExamples: topMatches.map(\.sample)
            )
        }

        let fallbackQuery = DurationFallbackQuery(
            listID: listID,
            normalizedCategory: normalizedCategory,
            baseEstimateMinutes: baseEstimateMinutes
        )
        return calibratedFallbackEstimate(
            query: fallbackQuery,
            samples: samples,
            topMatches: topMatches.map(\.sample),
            referenceDate: referenceDate
        )
    }

    /// Formats a compact (~60 token) few-shot duration anchor block for the on-device MLX planner prompt.
    public static func promptContextBlock(
        for query: String,
        tasks: [NebliiTask],
        referenceDate: Date = Date()
    ) -> String? {
        let samples = tasks.compactMap(TaskDurationSample.init(task:))
        return promptContextBlock(for: query, samples: samples, referenceDate: referenceDate)
    }

    /// Formats a compact few-shot duration anchor block from `TaskDurationSample` records.
    public static func promptContextBlock(
        for query: String,
        samples: [TaskDurationSample],
        referenceDate: Date = Date()
    ) -> String? {
        guard let estimate = estimate(
            forTitle: query,
            baseEstimateMinutes: 30,
            samples: samples,
            referenceDate: referenceDate
        ) else {
            return nil
        }

        var lines: [String] = ["[USER DURATION HISTORY]"]
        for sample in estimate.matchedExamples.prefix(3) {
            lines.append("- \"\(sample.title)\" (est \(sample.estimatedMinutes)m -> actual \(sample.actualMinutes)m)")
        }
        switch estimate.source {
        case .similarHistory:
            lines.append(
                "- Statistical anchor: ~\(estimate.suggestedMinutes)m (\(estimate.summaryLabel))."
            )
        case .categoryCalibration:
            let pct = Int(((estimate.calibrationMultiplier - 1.0) * 100.0).rounded())
            let sign = pct >= 0 ? "+" : ""
            lines.append(
                "- Personal pace adjustment: \(sign)\(pct)% vs initial estimates (anchor ~\(estimate.suggestedMinutes)m)."
            )
        }
        return lines.joined(separator: "\n")
    }

    /// Rounds continuous minutes to clean UX increments (5m steps for >= 10m), clamped to 5...240.
    public static func snapDuration(_ rawMinutes: Double) -> Int {
        let clamped = min(240.0, max(5.0, rawMinutes))
        if clamped < 10.0 {
            return Int(clamped.rounded())
        }
        return Int((clamped / 5.0).rounded()) * 5
    }

    /// Computes weighted median over `(value, weight)` pairs.
    public static func weightedMedian(values: [(Double, Double)]) -> Double {
        let valid = values.filter { $0.1 > 0 }.sorted { $0.0 < $1.0 }
        guard !valid.isEmpty else { return 30.0 }
        let totalWeight = valid.reduce(0.0) { $0 + $1.1 }
        let half = totalWeight / 2.0
        var cumulative = 0.0
        for (value, weight) in valid {
            cumulative += weight
            if cumulative >= half {
                return value
            }
        }
        return valid.last?.0 ?? 30.0
    }

    private struct ScoredDurationSample {
        let sample: TaskDurationSample
        let similarity: Double
        let weight: Double
    }

    private struct DurationFallbackQuery {
        let listID: UUID?
        let normalizedCategory: String?
        let baseEstimateMinutes: Int
    }

    private static func calibratedFallbackEstimate(
        query: DurationFallbackQuery,
        samples: [TaskDurationSample],
        topMatches: [TaskDurationSample],
        referenceDate: Date
    ) -> TaskDurationEstimate? {
        let scoped = samples.filter { sample in
            let sameList = query.listID != nil && sample.listID == query.listID
            let sameCat = query.normalizedCategory != nil
                && normalizeCategory(sample.categoryName) == query.normalizedCategory
            return sameList || sameCat
        }
        let pool = scoped.count >= 3 ? scoped : samples
        guard pool.count >= 3 else { return nil }

        let weightedRatios = pool.map { sample in
            (
                min(2.0, max(0.6, sample.ratio)),
                recencyWeight(completedAt: sample.completedAt, referenceDate: referenceDate)
            )
        }
        let multiplier = weightedMedian(values: weightedRatios)
        guard abs(multiplier - 1.0) >= 0.10 else { return nil }

        let calibrated = snapDuration(Double(max(5, query.baseEstimateMinutes)) * multiplier)
        return TaskDurationEstimate(
            suggestedMinutes: calibrated,
            confidence: scoped.count >= 3 ? 0.65 : 0.45,
            matchedSampleCount: pool.count,
            source: .categoryCalibration,
            calibrationMultiplier: multiplier,
            matchedExamples: topMatches.isEmpty ? Array(pool.prefix(3)) : topMatches
        )
    }

    private static func similarityScore(
        queryTitle: String,
        queryTokens: Set<String>,
        queryListID: UUID?,
        queryCategory: String?,
        sample: TaskDurationSample
    ) -> Double {
        let sampleTokens = normalizedTokens(from: sample.title)
        let lexical = tokenSimilarity(queryTokens, sampleTokens)
        let semantic = semanticSimilarity(queryTitle, sample.title)
        let baseText: Double
        if let semantic {
            baseText = (lexical * 0.55) + (semantic * 0.45)
        } else {
            baseText = lexical
        }

        var bonus = 0.0
        if let queryListID, queryListID == sample.listID {
            bonus += 0.15
        }
        if let queryCategory, queryCategory == normalizeCategory(sample.categoryName) {
            bonus += 0.12
        }
        return min(1.0, baseText + bonus)
    }

    private static func tokenSimilarity(_ lhs: Set<String>, _ rhs: Set<String>) -> Double {
        guard !lhs.isEmpty, !rhs.isEmpty else { return 0 }
        let intersection = lhs.intersection(rhs).count
        let union = lhs.union(rhs).count
        let jaccard = Double(intersection) / Double(max(1, union))
        var prefixMatches = 0
        for token in lhs where token.count >= 4 {
            if rhs.contains(where: { $0.hasPrefix(token.prefix(4)) }) {
                prefixMatches += 1
            }
        }
        let prefixRatio = Double(prefixMatches) / Double(max(1, lhs.count))
        return max(jaccard, (jaccard * 0.6) + (prefixRatio * 0.4))
    }

    private static func semanticSimilarity(_ lhs: String, _ rhs: String) -> Double? {
        #if canImport(NaturalLanguage)
        guard let embedding = NLEmbedding.sentenceEmbedding(for: .english) else {
            return nil
        }
        let distance = embedding.distance(between: lhs, and: rhs, distanceType: .cosine)
        guard distance.isFinite else { return nil }
        return max(0.0, min(1.0, 1.0 - (distance / 2.0)))
        #else
        _ = (lhs, rhs)
        return nil
        #endif
    }

    private static func recencyWeight(completedAt: Date, referenceDate: Date) -> Double {
        let ageDays = max(0.0, referenceDate.timeIntervalSince(completedAt) / 86_400.0)
        return max(0.25, exp(-ageDays / 60.0))
    }

    private static func normalizedTokens(from text: String) -> Set<String> {
        let folded = text.lowercased().folding(options: .diacriticInsensitive, locale: .current)
        let parts = folded.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return Set(parts.filter { $0.count >= 2 && !stopWords.contains($0) })
    }

    private static func normalizeCategory(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed.lowercased()
    }
}

import Foundation
import HealthKit

// MARK: - HealthKitManager

@Observable
final class HealthKitManager {

    // MARK: - Properties

    let isAvailable: Bool = HKHealthStore.isHealthDataAvailable()

    private let healthStore = HKHealthStore()

    // MARK: - Authorization

    func requestAuthorization() async {
        let typesToShare: Set<HKSampleType> = [
            HKQuantityType(.stepCount),
            HKQuantityType(.heartRate),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.bodyMass),
            HKQuantityType(.activeEnergyBurned)
        ]
        let typesToRead: Set<HKObjectType> = [
            HKQuantityType(.stepCount),
            HKQuantityType(.heartRate),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.bodyMass),
            HKQuantityType(.activeEnergyBurned)
        ]
        try? await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    func writeAuthorizationStatus(for type: HealthDataType) -> HKAuthorizationStatus {
        let sampleType: HKObjectType = switch type {
        case .steps:           HKQuantityType(.stepCount)
        case .heartRate:       HKQuantityType(.heartRate)
        case .sleep:           HKCategoryType(.sleepAnalysis)
        case .weight:          HKQuantityType(.bodyMass)
        case .activeCalories:  HKQuantityType(.activeEnergyBurned)
        }
        return healthStore.authorizationStatus(for: sampleType)
    }

    // MARK: - Write Methods (Sync from Google → HealthKit)

    func saveSteps(_ records: [StepRecord]) async throws {
        let samples: [HKSample] = records.map { record in
            HKQuantitySample(
                type: HKQuantityType(.stepCount),
                quantity: HKQuantity(unit: .count(), doubleValue: Double(record.count)),
                start: record.startDate,
                end: record.endDate,
                metadata: syncMetadata(googleId: record.googleId)
            )
        }
        try await saveBatched(samples)
    }

    func saveHeartRate(_ records: [HeartRateRecord]) async throws {
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let samples: [HKSample] = records.map { record in
            HKQuantitySample(
                type: HKQuantityType(.heartRate),
                quantity: HKQuantity(unit: bpmUnit, doubleValue: record.bpm),
                start: record.date,
                end: record.date,
                metadata: syncMetadata(googleId: record.googleId)
            )
        }
        try await saveBatched(samples)
    }

    func saveSleep(_ sessions: [SleepSession]) async throws {
        let samples: [HKSample] = sessions.flatMap { session in
            session.stages.map { stage in
                HKCategorySample(
                    type: HKCategoryType(.sleepAnalysis),
                    value: stage.stage.toHealthKit().rawValue,
                    start: stage.startDate,
                    end: stage.endDate,
                    metadata: syncMetadata(googleId: stage.googleId)
                )
            }
        }
        try await saveBatched(samples)
    }

    func saveWeight(_ records: [WeightRecord]) async throws {
        let samples: [HKSample] = records.map { record in
            HKQuantitySample(
                type: HKQuantityType(.bodyMass),
                quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: record.kg),
                start: record.date,
                end: record.date,
                metadata: syncMetadata(googleId: record.googleId)
            )
        }
        try await saveBatched(samples)
    }

    func saveCalories(_ records: [CalorieRecord]) async throws {
        let samples: [HKSample] = records.map { record in
            HKQuantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                quantity: HKQuantity(unit: .kilocalorie(), doubleValue: record.kcal),
                start: record.startDate,
                end: record.endDate,
                metadata: syncMetadata(googleId: record.googleId)
            )
        }
        try await saveBatched(samples)
    }

    // MARK: - Read Methods (HealthKit → Export)

    /// Reads daily step totals using HKStatisticsCollectionQuery with .cumulativeSum
    /// for automatic cross-source deduplication.
    func readSteps(from startDate: Date, to endDate: Date) async throws -> [(startDate: Date, endDate: Date, count: Int, source: String)] {
        let quantityType = HKQuantityType(.stepCount)
        let statistics = try await queryCumulativeStatistics(
            type: quantityType,
            unit: .count(),
            from: startDate,
            to: endDate
        )
        return statistics.map { stat in
            (startDate: stat.startDate, endDate: stat.endDate, count: Int(stat.value), source: stat.source)
        }
    }

    /// Reads daily calorie totals using HKStatisticsCollectionQuery with .cumulativeSum.
    func readCalories(from startDate: Date, to endDate: Date) async throws -> [(startDate: Date, endDate: Date, kcal: Double, source: String)] {
        let quantityType = HKQuantityType(.activeEnergyBurned)
        let statistics = try await queryCumulativeStatistics(
            type: quantityType,
            unit: .kilocalorie(),
            from: startDate,
            to: endDate
        )
        return statistics.map { stat in
            (startDate: stat.startDate, endDate: stat.endDate, kcal: stat.value, source: stat.source)
        }
    }

    /// Reads heart rate samples using HKSampleQuery with date predicate.
    func readHeartRate(from startDate: Date, to endDate: Date) async throws -> [(date: Date, bpm: Double, source: String)] {
        let quantityType = HKQuantityType(.heartRate)
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let samples = try await queryQuantitySamples(type: quantityType, from: startDate, to: endDate)
        return samples.map { sample in
            (
                date: sample.startDate,
                bpm: sample.quantity.doubleValue(for: bpmUnit),
                source: sample.sourceRevision.source.name
            )
        }
    }

    /// Reads weight samples using HKSampleQuery with date predicate.
    func readWeight(from startDate: Date, to endDate: Date) async throws -> [(date: Date, kg: Double, source: String)] {
        let quantityType = HKQuantityType(.bodyMass)
        let samples = try await queryQuantitySamples(type: quantityType, from: startDate, to: endDate)
        return samples.map { sample in
            (
                date: sample.startDate,
                kg: sample.quantity.doubleValue(for: .gramUnit(with: .kilo)),
                source: sample.sourceRevision.source.name
            )
        }
    }

    /// Reads sleep analysis samples using HKSampleQuery.
    func readSleep(from startDate: Date, to endDate: Date) async throws -> [(startDate: Date, endDate: Date, stage: String, source: String)] {
        let categoryType = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: categoryType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let samples = results as? [HKCategorySample] else {
                    continuation.resume(returning: [])
                    return
                }
                let records = samples.map { sample in
                    let stageName = Self.sleepStageName(
                        from: HKCategoryValueSleepAnalysis(rawValue: sample.value)
                    )
                    return (
                        startDate: sample.startDate,
                        endDate: sample.endDate,
                        stage: stageName,
                        source: sample.sourceRevision.source.name
                    )
                }
                continuation.resume(returning: records)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Private Helpers

    private func syncMetadata(googleId: String) -> [String: Any] {
        [
            HKMetadataKeySyncIdentifier: googleId,
            HKMetadataKeySyncVersion: 1
        ]
    }

    private func saveBatched(_ samples: [HKSample]) async throws {
        let batchSize = Config.healthKitBatchSize
        for batchStart in stride(from: 0, to: samples.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, samples.count)
            let batch = Array(samples[batchStart..<batchEnd])
            try await healthStore.save(batch)
        }
    }

    /// Uses HKStatisticsCollectionQuery with .cumulativeSum for daily aggregates.
    /// This auto-deduplicates across sources, matching what Apple Health shows.
    private func queryCumulativeStatistics(
        type: HKQuantityType,
        unit: HKUnit,
        from startDate: Date,
        to endDate: Date
    ) async throws -> [(startDate: Date, endDate: Date, value: Double, source: String)] {
        let calendar = Calendar.current
        let anchorDate = calendar.startOfDay(for: startDate)
        let interval = DateComponents(day: 1)
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: anchorDate,
                intervalComponents: interval
            )

            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let collection else {
                    continuation.resume(returning: [])
                    return
                }
                var results: [(startDate: Date, endDate: Date, value: Double, source: String)] = []
                collection.enumerateStatistics(from: startDate, to: endDate) { statistics, _ in
                    if let quantity = statistics.sumQuantity() {
                        let value = quantity.doubleValue(for: unit)
                        // HKStatisticsCollectionQuery merges sources; attribute to the most
                        // contributing source when available, otherwise use "Multiple Sources".
                        let sourceName: String
                        if let sources = statistics.sources, sources.count == 1 {
                            sourceName = sources[0].name
                        } else if let sources = statistics.sources, !sources.isEmpty {
                            sourceName = "Multiple Sources"
                        } else {
                            sourceName = "Unknown"
                        }
                        results.append((
                            startDate: statistics.startDate,
                            endDate: statistics.endDate,
                            value: value,
                            source: sourceName
                        ))
                    }
                }
                continuation.resume(returning: results)
            }
            healthStore.execute(query)
        }
    }

    /// Generic sample query for discrete quantity types (heart rate, weight).
    private func queryQuantitySamples(
        type: HKQuantityType,
        from startDate: Date,
        to endDate: Date
    ) async throws -> [HKQuantitySample] {
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, results, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let samples = (results as? [HKQuantitySample]) ?? []
                continuation.resume(returning: samples)
            }
            healthStore.execute(query)
        }
    }

    /// Maps HKCategoryValueSleepAnalysis back to a human-readable stage name for export.
    private static func sleepStageName(from value: HKCategoryValueSleepAnalysis?) -> String {
        guard let value else { return "unknown" }
        switch value {
        case .awake:                        return "awake"
        case .asleepCore:                   return "light"
        case .asleepDeep:                   return "deep"
        case .asleepREM:                    return "rem"
        case .inBed:                        return "inBed"
        case .asleepUnspecified:            return "asleep"
        @unknown default:                   return "unknown"
        }
    }
}

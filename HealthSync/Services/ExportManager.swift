import Foundation
import HealthKit

// MARK: - Export Data Structures

struct ExportStepRecord: Codable {
    let timestampStart: String
    let timestampEnd: String
    let count: Int
    let source: String
}

struct ExportHeartRateRecord: Codable {
    let timestamp: String
    let bpm: Double
    let source: String
}

struct ExportSleepRecord: Codable {
    let timestampStart: String
    let timestampEnd: String
    let stage: String
    let source: String
}

struct ExportWeightRecord: Codable {
    let timestamp: String
    let kg: Double
    let source: String
}

struct ExportCalorieRecord: Codable {
    let timestampStart: String
    let timestampEnd: String
    let kcal: Double
    let source: String
}

struct DateRange: Codable {
    let from: String
    let to: String
}

struct HealthExport: Codable {
    let exportDate: String
    let timezone: String
    let dateRange: DateRange
    let steps: [ExportStepRecord]?
    let heartRate: [ExportHeartRateRecord]?
    let sleep: [ExportSleepRecord]?
    let weight: [ExportWeightRecord]?
    let activeCalories: [ExportCalorieRecord]?
}

// MARK: - ExportManager

final class ExportManager {

    // MARK: - Formatters

    private let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = .current
        return f
    }()

    private let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    // MARK: - CSV Export

    func exportToCSV(
        types: Set<HealthDataType>,
        from startDate: Date,
        to endDate: Date,
        healthKitManager: HealthKitManager
    ) async throws -> [URL] {
        let startStr = dateOnlyFormatter.string(from: startDate)
        let endStr = dateOnlyFormatter.string(from: endDate)
        var fileURLs: [URL] = []

        for type in types.sorted(by: { $0.rawValue < $1.rawValue }) {
            try Task.checkCancellation()

            let (header, rows) = try await csvContent(
                for: type,
                from: startDate,
                to: endDate,
                healthKitManager: healthKitManager
            )
            let filename = "\(csvFilenamePrefix(for: type))_\(startStr)_\(endStr).csv"
            let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

            var content = header + "\n"
            for row in rows {
                content += row + "\n"
            }
            try content.write(to: fileURL, atomically: true, encoding: .utf8)
            fileURLs.append(fileURL)
        }

        return fileURLs
    }

    // MARK: - JSON Export

    func exportToJSON(
        types: Set<HealthDataType>,
        from startDate: Date,
        to endDate: Date,
        healthKitManager: HealthKitManager
    ) async throws -> URL {
        let startStr = dateOnlyFormatter.string(from: startDate)
        let endStr = dateOnlyFormatter.string(from: endDate)

        var stepRecords: [ExportStepRecord]?
        var heartRateRecords: [ExportHeartRateRecord]?
        var sleepRecords: [ExportSleepRecord]?
        var weightRecords: [ExportWeightRecord]?
        var calorieRecords: [ExportCalorieRecord]?

        for type in types.sorted(by: { $0.rawValue < $1.rawValue }) {
            try Task.checkCancellation()

            switch type {
            case .steps:
                let data = try await healthKitManager.readSteps(from: startDate, to: endDate)
                stepRecords = data.map { record in
                    ExportStepRecord(
                        timestampStart: isoFormatter.string(from: record.startDate),
                        timestampEnd: isoFormatter.string(from: record.endDate),
                        count: record.count,
                        source: record.source
                    )
                }

            case .heartRate:
                let data = try await healthKitManager.readHeartRate(from: startDate, to: endDate)
                heartRateRecords = data.map { record in
                    ExportHeartRateRecord(
                        timestamp: isoFormatter.string(from: record.date),
                        bpm: record.bpm,
                        source: record.source
                    )
                }

            case .sleep:
                let data = try await healthKitManager.readSleep(from: startDate, to: endDate)
                sleepRecords = data.map { record in
                    ExportSleepRecord(
                        timestampStart: isoFormatter.string(from: record.startDate),
                        timestampEnd: isoFormatter.string(from: record.endDate),
                        stage: record.stage,
                        source: record.source
                    )
                }

            case .weight:
                let data = try await healthKitManager.readWeight(from: startDate, to: endDate)
                weightRecords = data.map { record in
                    ExportWeightRecord(
                        timestamp: isoFormatter.string(from: record.date),
                        kg: record.kg,
                        source: record.source
                    )
                }

            case .activeCalories:
                let data = try await healthKitManager.readCalories(from: startDate, to: endDate)
                calorieRecords = data.map { record in
                    ExportCalorieRecord(
                        timestampStart: isoFormatter.string(from: record.startDate),
                        timestampEnd: isoFormatter.string(from: record.endDate),
                        kcal: record.kcal,
                        source: record.source
                    )
                }
            }
        }

        let export = HealthExport(
            exportDate: isoFormatter.string(from: Date()),
            timezone: TimeZone.current.identifier,
            dateRange: DateRange(from: startStr, to: endStr),
            steps: stepRecords,
            heartRate: heartRateRecords,
            sleep: sleepRecords,
            weight: weightRecords,
            activeCalories: calorieRecords
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let jsonData = try encoder.encode(export)

        let filename = "health_export_\(startStr)_\(endStr).json"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try jsonData.write(to: fileURL)

        return fileURL
    }

    // MARK: - Private CSV Helpers

    private func csvFilenamePrefix(for type: HealthDataType) -> String {
        switch type {
        case .steps:           return "steps"
        case .heartRate:       return "heart_rate"
        case .sleep:           return "sleep"
        case .weight:          return "weight"
        case .activeCalories:  return "active_calories"
        }
    }

    private func csvContent(
        for type: HealthDataType,
        from startDate: Date,
        to endDate: Date,
        healthKitManager: HealthKitManager
    ) async throws -> (header: String, rows: [String]) {
        switch type {
        case .steps:
            let data = try await healthKitManager.readSteps(from: startDate, to: endDate)
            let header = "timestamp_start,timestamp_end,count,source"
            let rows = data.map { record in
                let start = isoFormatter.string(from: record.startDate)
                let end = isoFormatter.string(from: record.endDate)
                return "\(start),\(end),\(record.count),\(escapeCSV(record.source))"
            }
            return (header, rows)

        case .heartRate:
            let data = try await healthKitManager.readHeartRate(from: startDate, to: endDate)
            let header = "timestamp,bpm,source"
            let rows = data.map { record in
                let ts = isoFormatter.string(from: record.date)
                return "\(ts),\(record.bpm),\(escapeCSV(record.source))"
            }
            return (header, rows)

        case .sleep:
            let data = try await healthKitManager.readSleep(from: startDate, to: endDate)
            let header = "timestamp_start,timestamp_end,stage,source"
            let rows = data.map { record in
                let start = isoFormatter.string(from: record.startDate)
                let end = isoFormatter.string(from: record.endDate)
                return "\(start),\(end),\(record.stage),\(escapeCSV(record.source))"
            }
            return (header, rows)

        case .weight:
            let data = try await healthKitManager.readWeight(from: startDate, to: endDate)
            let header = "timestamp,kg,source"
            let rows = data.map { record in
                let ts = isoFormatter.string(from: record.date)
                return "\(ts),\(record.kg),\(escapeCSV(record.source))"
            }
            return (header, rows)

        case .activeCalories:
            let data = try await healthKitManager.readCalories(from: startDate, to: endDate)
            let header = "timestamp_start,timestamp_end,kcal,source"
            let rows = data.map { record in
                let start = isoFormatter.string(from: record.startDate)
                let end = isoFormatter.string(from: record.endDate)
                return "\(start),\(end),\(record.kcal),\(escapeCSV(record.source))"
            }
            return (header, rows)
        }
    }

    /// Escapes a CSV field value. Wraps in quotes if it contains commas, quotes, or newlines.
    private func escapeCSV(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}

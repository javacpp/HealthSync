import Foundation
import HealthKit

struct StepRecord: Codable, Identifiable {
    var id: String { googleId }
    let startDate: Date
    let endDate: Date
    let count: Int
    let googleId: String
}

struct HeartRateRecord: Codable, Identifiable {
    var id: String { googleId }
    let date: Date
    let bpm: Double
    let googleId: String
}

struct SleepSession: Codable {
    let stages: [SleepStageRecord]
}

struct SleepStageRecord: Codable, Identifiable {
    var id: String { googleId }
    let startDate: Date
    let endDate: Date
    let stage: SleepStage
    let googleId: String
}

struct WeightRecord: Codable, Identifiable {
    var id: String { googleId }
    let date: Date
    let kg: Double
    let googleId: String
}

struct CalorieRecord: Codable, Identifiable {
    var id: String { googleId }
    let startDate: Date
    let endDate: Date
    let kcal: Double
    let googleId: String
}

/// Maps between Google Health API sleep stage strings and Apple HealthKit values.
enum SleepStage: String, Codable, CaseIterable {
    case awake = "AWAKE"
    case light = "LIGHT"
    case deep  = "DEEP"
    case rem   = "REM"

    func toHealthKit() -> HKCategoryValueSleepAnalysis {
        switch self {
        case .awake: return .awake
        case .light: return .asleepCore
        case .deep:  return .asleepDeep
        case .rem:   return .asleepREM
        }
    }

    var displayName: String {
        switch self {
        case .awake: return "Awake"
        case .light: return "Light"
        case .deep:  return "Deep"
        case .rem:   return "REM"
        }
    }
}

enum HealthDataType: String, CaseIterable, Identifiable {
    case steps, heartRate, sleep, weight, activeCalories
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .steps: return "Steps"
        case .heartRate: return "Heart Rate"
        case .sleep: return "Sleep"
        case .weight: return "Weight"
        case .activeCalories: return "Active Calories"
        }
    }

    var systemImage: String {
        switch self {
        case .steps: return "figure.walk"
        case .heartRate: return "heart.fill"
        case .sleep: return "bed.double.fill"
        case .weight: return "scalemass.fill"
        case .activeCalories: return "flame.fill"
        }
    }
}

enum ExportFormat: String, CaseIterable {
    case csv, json
    var displayName: String { rawValue.uppercased() }
}

/// Result of syncing a single data type
struct SyncTypeResult: Identifiable {
    let id = UUID()
    let dataType: HealthDataType
    let recordCount: Int
    let error: String?

    var succeeded: Bool { error == nil }
}

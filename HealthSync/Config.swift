import Foundation

enum Config {
    static var googleClientID: String {
        Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as? String ?? ""
    }
    static let googleHealthBaseURL: String = "https://health.googleapis.com/v4/users/me"
    static let googleScopes: [String] = [
        "https://www.googleapis.com/auth/googlehealth.activity_and_fitness.readonly",
        "https://www.googleapis.com/auth/googlehealth.sleep.readonly",
        "https://www.googleapis.com/auth/googlehealth.health_metrics_and_measurements.readonly"
    ]
    static let healthKitBatchSize: Int = 500
    static let syncChunkDays: Int = 7
    static let maxRetryAttempts: Int = 3
    static let maxPageSize: Int = 5000
}

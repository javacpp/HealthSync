import Foundation

actor GoogleHealthService {
    private let baseURL = Config.googleHealthBaseURL
    private let session = URLSession.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    /// Decodes JSON data with diagnostic error reporting.
    /// On failure, includes the raw JSON in the error description so it's visible in the UI.
    private func diagnosticDecode<T: Decodable>(_ type: T.Type, from data: Data, label: String) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            let rawJSON = String(data: data, encoding: .utf8) ?? "<binary data>"
            let truncated = String(rawJSON.prefix(500))
            print("[\(label)] Decode FAILED: \(error)")
            print("[\(label)] Raw JSON: \(truncated)")
            throw GoogleHealthError.decodingFailed(
                dataType: label,
                detail: "\(error)",
                rawJSON: truncated
            )
        }
    }

    // MARK: - Public Fetch Methods

    func fetchSteps(token: String, from startDate: Date, to endDate: Date) async throws -> [StepRecord] {
        var allRecords: [StepRecord] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: "steps",
                filterField: "steps.interval.start_time",
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken
            )
            let response = try diagnosticDecode(StepsResponse.self, from: data, label: "steps")
            let records = response.dataPoints.map { dp in
                let start = dp.steps.interval.startTime
                let end = dp.steps.interval.endTime
                let count = Int(dp.steps.count) ?? 0
                let googleId = dp.dataPointName ?? "steps-\(start)-\(end)-\(count)"
                return StepRecord(
                    startDate: start,
                    endDate: end,
                    count: count,
                    googleId: googleId
                )
            }
            allRecords.append(contentsOf: records)
            pageToken = response.nextPageToken
        } while pageToken != nil

        return allRecords
    }

    func fetchHeartRate(token: String, from startDate: Date, to endDate: Date) async throws -> [HeartRateRecord] {
        var allRecords: [HeartRateRecord] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: "heart-rate",
                filterField: "heart_rate.sample_time.physical_time",
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken
            )
            let response = try diagnosticDecode(HeartRateResponse.self, from: data, label: "heart-rate")
            let records = response.dataPoints.map { dp in
                let date = dp.heartRate.sampleTime.physicalTime
                let bpm = Double(dp.heartRate.beatsPerMinute) ?? 0.0
                let googleId = dp.dataPointName ?? "heart-rate-\(date)-\(bpm)"
                return HeartRateRecord(
                    date: date,
                    bpm: bpm,
                    googleId: googleId
                )
            }
            allRecords.append(contentsOf: records)
            pageToken = response.nextPageToken
        } while pageToken != nil

        return allRecords
    }

    func fetchSleep(token: String, from startDate: Date, to endDate: Date) async throws -> [SleepSession] {
        var allSessions: [SleepSession] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: "sleep",
                filterField: "sleep.interval.end_time",
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken,
                pageSize: 25
            )
            let response = try diagnosticDecode(SleepResponse.self, from: data, label: "sleep")
            let sessions = response.dataPoints.map { dp in
                SleepSession(stages: dp.sleep.stages.compactMap { stage in
                    guard let sleepStage = SleepStage(rawValue: stage.stage) else { return nil }
                    let start = stage.startTime
                    let end = stage.endTime
                    let nameVal = dp.dataPointName ?? "sleep"
                    return SleepStageRecord(
                        startDate: start,
                        endDate: end,
                        stage: sleepStage,
                        googleId: "\(nameVal)-\(stage.stage)-\(start)"
                    )
                })
            }
            allSessions.append(contentsOf: sessions)
            pageToken = response.nextPageToken
        } while pageToken != nil

        return allSessions
    }

    func fetchWeight(token: String, from startDate: Date, to endDate: Date) async throws -> [WeightRecord] {
        var allRecords: [WeightRecord] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: "weight",
                filterField: "weight.sample_time.physical_time",
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken
            )
            let response = try diagnosticDecode(WeightResponse.self, from: data, label: "weight")
            let records = response.dataPoints.map { dp in
                let date = dp.weight.sampleTime.physicalTime
                let kg = dp.weight.weightGrams / 1000.0
                let googleId = dp.dataPointName ?? "weight-\(date)-\(kg)"
                return WeightRecord(
                    date: date,
                    kg: kg,
                    googleId: googleId
                )
            }
            allRecords.append(contentsOf: records)
            pageToken = response.nextPageToken
        } while pageToken != nil

        return allRecords
    }

    func fetchActiveCalories(token: String, from startDate: Date, to endDate: Date) async throws -> [CalorieRecord] {
        var allRecords: [CalorieRecord] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: "active-energy-burned",
                filterField: "active_energy_burned.interval.start_time",
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken
            )
            let response = try diagnosticDecode(CalorieResponse.self, from: data, label: "active-energy-burned")
            let records = response.dataPoints.map { dp in
                let start = dp.activeEnergyBurned.interval.startTime
                let end = dp.activeEnergyBurned.interval.endTime
                let kcal = dp.activeEnergyBurned.kcal
                let googleId = dp.dataPointName ?? "calories-\(start)-\(end)-\(kcal)"
                return CalorieRecord(
                    startDate: start,
                    endDate: end,
                    kcal: kcal,
                    googleId: googleId
                )
            }
            allRecords.append(contentsOf: records)
            pageToken = response.nextPageToken
        } while pageToken != nil

        return allRecords
    }

    // MARK: - Raw JSON Fetch (for export)

    /// Fetches all pages of raw JSON for the given data type and returns
    /// the original Google Health API response with all dataPoints merged.
    func fetchRawJSON(
        dataType: HealthDataType,
        token: String,
        from startDate: Date,
        to endDate: Date
    ) async throws -> Data {
        let (apiDataType, filterField, pageSize) = apiParams(for: dataType)
        var allDataPoints: [[String: Any]] = []
        var pageToken: String? = nil

        repeat {
            try Task.checkCancellation()
            let (data, _) = try await fetchPage(
                dataType: apiDataType,
                filterField: filterField,
                token: token,
                startDate: startDate,
                endDate: endDate,
                pageToken: pageToken,
                pageSize: pageSize
            )
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                break
            }
            if let points = json["dataPoints"] as? [[String: Any]] {
                allDataPoints.append(contentsOf: points)
            }
            pageToken = json["nextPageToken"] as? String
        } while pageToken != nil

        let merged: [String: Any] = ["dataPoints": allDataPoints]
        return try JSONSerialization.data(withJSONObject: merged, options: [.prettyPrinted, .sortedKeys])
    }

    /// Maps HealthDataType to the API path, filter field, and page size used by fetchPage.
    private func apiParams(for type: HealthDataType) -> (dataType: String, filterField: String, pageSize: Int) {
        switch type {
        case .steps:
            return ("steps", "steps.interval.start_time", Config.maxPageSize)
        case .heartRate:
            return ("heart-rate", "heart_rate.sample_time.physical_time", Config.maxPageSize)
        case .sleep:
            return ("sleep", "sleep.interval.end_time", 25)
        case .weight:
            return ("weight", "weight.sample_time.physical_time", Config.maxPageSize)
        case .activeCalories:
            return ("active-energy-burned", "active_energy_burned.interval.start_time", Config.maxPageSize)
        }
    }

    // MARK: - Private Networking

    private func fetchPage(
        dataType: String,
        filterField: String,
        token: String,
        startDate: Date,
        endDate: Date,
        pageToken: String? = nil,
        pageSize: Int = Config.maxPageSize
    ) async throws -> (Data, URLResponse) {
        let formatter = ISO8601DateFormatter()
        let startStr = formatter.string(from: startDate)
        let endStr = formatter.string(from: endDate)

        let filter = "\(filterField) >= \"\(startStr)\" AND \(filterField) < \"\(endStr)\""

        var components = URLComponents(string: "\(baseURL)/dataTypes/\(dataType)/dataPoints:reconcile")
        components?.queryItems = [
            URLQueryItem(name: "filter", value: filter),
            URLQueryItem(name: "pageSize", value: "\(pageSize)")
        ]
        if let pageToken = pageToken {
            components?.queryItems?.append(URLQueryItem(name: "pageToken", value: pageToken))
        }

        guard let url = components?.url else {
            throw GoogleHealthError.invalidURL
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        print("[\(dataType)] Request URL: \(url.absoluteString)")

        var lastError: Error = GoogleHealthError.unknown
        for attempt in 0..<Config.maxRetryAttempts {
            do {
                let (data, response) = try await session.data(for: request)

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw GoogleHealthError.invalidResponse
                }

                switch httpResponse.statusCode {
                case 200:
                    if let jsonString = String(data: data, encoding: .utf8) {
                        print("[\(dataType)] API Response (\(data.count) bytes): \(jsonString.prefix(2000))")
                    }
                    return (data, response)
                case 429:
                    let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After")
                    let delay = retryAfter.flatMap(Double.init) ?? pow(2.0, Double(attempt))
                    try await Task.sleep(for: .seconds(min(delay, 60)))
                    continue
                case 401:
                    throw GoogleHealthError.unauthorized
                default:
                    let body = String(data: data, encoding: .utf8) ?? "no body"
                    print("[\(dataType)] API Error \(httpResponse.statusCode): \(body)")
                    throw GoogleHealthError.httpError(statusCode: httpResponse.statusCode, body: body)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as GoogleHealthError {
                if case .unauthorized = error { throw error }
                lastError = error
                if attempt < Config.maxRetryAttempts - 1 {
                    try await Task.sleep(for: .seconds(pow(2.0, Double(attempt))))
                }
            } catch {
                lastError = error
                if attempt < Config.maxRetryAttempts - 1 {
                    try await Task.sleep(for: .seconds(pow(2.0, Double(attempt))))
                }
            }
        }
        throw lastError
    }
}

// MARK: - Errors

enum GoogleHealthError: LocalizedError {
    case invalidURL
    case invalidResponse
    case unauthorized
    case httpError(statusCode: Int, body: String)
    case decodingFailed(dataType: String, detail: String, rawJSON: String)
    case unknown

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .unauthorized:
            return "Authentication expired. Please sign in again."
        case .httpError(let code, let body):
            return "Server error (\(code)): \(body)"
        case .decodingFailed(let dataType, let detail, let rawJSON):
            return "[\(dataType)] Decode error: \(detail)\n\nRaw API response:\n\(rawJSON)"
        case .unknown:
            return "An unknown error occurred"
        }
    }
}

// MARK: - Shared Response Structures

private struct ObservationTimeInterval: Decodable {
    let startTime: Date
    let endTime: Date
}

// MARK: - Steps Response Models

private struct StepsResponse: Decodable {
    let dataPoints: [StepsDataPoint]
    let nextPageToken: String?

    enum CodingKeys: String, CodingKey {
        case dataPoints, nextPageToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dataPoints = try container.decodeIfPresent([StepsDataPoint].self, forKey: .dataPoints) ?? []
        nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
    }
}

private struct StepsDataPoint: Decodable {
    let dataPointName: String?
    let steps: StepsPayload
}

private struct StepsPayload: Decodable {
    let interval: ObservationTimeInterval
    let count: String
}

// MARK: - Heart Rate Response Models

private struct HeartRateResponse: Decodable {
    let dataPoints: [HeartRateDataPoint]
    let nextPageToken: String?

    enum CodingKeys: String, CodingKey {
        case dataPoints, nextPageToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dataPoints = try container.decodeIfPresent([HeartRateDataPoint].self, forKey: .dataPoints) ?? []
        nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
    }
}

private struct HeartRateDataPoint: Decodable {
    let dataPointName: String?
    let heartRate: HeartRatePayload
}

private struct HeartRatePayload: Decodable {
    let sampleTime: HeartRateSampleTime
    let beatsPerMinute: String
}

private struct HeartRateSampleTime: Decodable {
    let physicalTime: Date
}

// MARK: - Sleep Response Models

private struct SleepResponse: Decodable {
    let dataPoints: [SleepDataPoint]
    let nextPageToken: String?

    enum CodingKeys: String, CodingKey {
        case dataPoints, nextPageToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dataPoints = try container.decodeIfPresent([SleepDataPoint].self, forKey: .dataPoints) ?? []
        nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
    }
}

private struct SleepDataPoint: Decodable {
    let dataPointName: String?
    let sleep: SleepPayload
}

private struct SleepPayload: Decodable {
    let interval: ObservationTimeInterval
    let stages: [SleepStageData]
}

private struct SleepStageData: Decodable {
    let stage: String
    let startTime: Date
    let endTime: Date

    enum CodingKeys: String, CodingKey {
        case stage = "type"
        case startTime
        case endTime
    }
}

// MARK: - Weight Response Models

private struct WeightResponse: Decodable {
    let dataPoints: [WeightDataPoint]
    let nextPageToken: String?

    enum CodingKeys: String, CodingKey {
        case dataPoints, nextPageToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dataPoints = try container.decodeIfPresent([WeightDataPoint].self, forKey: .dataPoints) ?? []
        nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
    }
}

private struct WeightDataPoint: Decodable {
    let dataPointName: String?
    let weight: WeightPayload
}

private struct WeightPayload: Decodable {
    let sampleTime: WeightSampleTime
    let weightGrams: Double
}

private struct WeightSampleTime: Decodable {
    let physicalTime: Date
}

// MARK: - Calorie Response Models

private struct CalorieResponse: Decodable {
    let dataPoints: [CalorieDataPoint]
    let nextPageToken: String?

    enum CodingKeys: String, CodingKey {
        case dataPoints, nextPageToken
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dataPoints = try container.decodeIfPresent([CalorieDataPoint].self, forKey: .dataPoints) ?? []
        nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
    }
}

private struct CalorieDataPoint: Decodable {
    let dataPointName: String?
    let activeEnergyBurned: CaloriePayload
}

private struct CaloriePayload: Decodable {
    let interval: ObservationTimeInterval
    let kcal: Double
}

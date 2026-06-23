import SwiftUI

// MARK: - SyncView

struct SyncView: View {
    @Environment(GoogleAuthManager.self) private var authManager
    @Environment(HealthKitManager.self) private var healthKitManager

    @State private var syncTask: Task<Void, Never>?
    @State private var isSyncing = false
    @State private var syncResults: [SyncTypeResult] = []
    @State private var startDate = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
    @State private var endDate = Date.now
    @State private var showDuplicateWarning = false
    @AppStorage("hasShownDuplicateWarning") private var hasShownDuplicateWarning = false

    @AppStorage("syncSteps") private var syncSteps = true
    @AppStorage("syncHeartRate") private var syncHeartRate = true
    @AppStorage("syncSleep") private var syncSleep = true
    @AppStorage("syncWeight") private var syncWeight = true
    @AppStorage("syncActiveCalories") private var syncActiveCalories = true

    private func isSyncEnabled(for type: HealthDataType) -> Bool {
        switch type {
        case .steps: return syncSteps
        case .heartRate: return syncHeartRate
        case .sleep: return syncSleep
        case .weight: return syncWeight
        case .activeCalories: return syncActiveCalories
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if authManager.isSignedIn {
                    signedInContent
                } else {
                    signInPrompt
                }
            }
            .navigationTitle("Sync")
        }
    }

    // MARK: - Sign-In Prompt

    private var signInPrompt: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "heart.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.red)

            Text("HealthSync")
                .font(.largeTitle.bold())

            Text("Sync your Google Health data to Apple Health. Sign in with your Google account to get started.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button {
                authManager.signIn()
            } label: {
                HStack {
                    Image(systemName: "person.circle.fill")
                    Text("Sign in with Google")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(.blue)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, 40)

            Spacer()
        }
    }

    // MARK: - Signed-In Content

    private var signedInContent: some View {
        List {
            accountSection
            dateRangeSection
            syncActionSection
            if !syncResults.isEmpty {
                resultsSection
            }
        }
        .alert("Duplicate Data Warning", isPresented: $showDuplicateWarning) {
            Button("I Understand", role: .cancel) {
                hasShownDuplicateWarning = true
                startSync()
            }
        } message: {
            Text("If you also track steps with Apple Watch or iPhone, syncing Google Health steps may cause double-counting in some views. After syncing, check Health → Steps → Data Sources & Access to set source priority.")
        }
    }

    // MARK: - Account Section

    private var accountSection: some View {
        Section {
            HStack(spacing: 12) {
                if let imageURL = authManager.userProfileImageURL {
                    AsyncImage(url: imageURL) { image in
                        image
                            .resizable()
                            .scaledToFill()
                    } placeholder: {
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
                } else {
                    Image(systemName: "person.crop.circle.fill")
                        .resizable()
                        .frame(width: 44, height: 44)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    if !authManager.userName.isEmpty {
                        Text(authManager.userName)
                            .font(.headline)
                    }
                    if !authManager.userEmail.isEmpty {
                        Text(authManager.userEmail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Date Range Section

    private var dateRangeSection: some View {
        Section("Date Range") {
            DatePicker("Start", selection: $startDate, in: ...endDate, displayedComponents: .date)
            DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)

            HStack(spacing: 12) {
                presetButton("7 Days", days: 7)
                presetButton("30 Days", days: 30)
                presetButton("90 Days", days: 90)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func presetButton(_ title: String, days: Int) -> some View {
        Button(title) {
            endDate = .now
            startDate = Calendar.current.date(byAdding: .day, value: -days, to: .now)!
        }
        .buttonStyle(.bordered)
        .font(.subheadline)
    }

    // MARK: - Sync Action Section

    @ViewBuilder
    private var syncActionSection: some View {
        Section {
            if isSyncing {
                HStack {
                    ProgressView()
                        .padding(.trailing, 4)
                    Text("Syncing…")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel", role: .destructive) {
                        syncTask?.cancel()
                    }
                }
            } else {
                Button {
                    if !hasShownDuplicateWarning {
                        showDuplicateWarning = true
                    } else {
                        startSync()
                    }
                } label: {
                    HStack {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("Sync Now")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }
        }
    }

    // MARK: - Results Section

    private var resultsSection: some View {
        Section("Results") {
            ForEach(syncResults) { result in
                HStack {
                    Image(systemName: result.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(result.succeeded ? .green : .red)

                    Text(result.dataType.displayName)
                        .font(.body)

                    Spacer()

                    if result.succeeded {
                        Text("\(result.recordCount) records")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    } else if let error = result.error {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.caption)
                            .lineLimit(2)
                    }

                    if !result.succeeded {
                        Button("Retry") {
                            retrySync(for: result.dataType)
                        }
                        .buttonStyle(.bordered)
                        .font(.caption)
                    }
                }
            }
        }
    }

    // MARK: - Sync Logic

    private func startSync() {
        syncResults = []
        isSyncing = true

        syncTask = Task {
            defer { isSyncing = false }

            guard let token = await authManager.getAccessToken() else {
                syncResults = [SyncTypeResult(dataType: .steps, recordCount: 0, error: "Unable to get access token. Please sign in again.")]
                return
            }

            let service = GoogleHealthService()
            var results: [SyncTypeResult] = []

            for type in HealthDataType.allCases {
                if Task.isCancelled { break }
                guard isSyncEnabled(for: type) else { continue }

                let result = await syncSingleType(type, token: token, service: service)
                results.append(result)
                syncResults = results
            }
        }
    }

    private func retrySync(for type: HealthDataType) {
        isSyncing = true

        syncTask = Task {
            defer { isSyncing = false }

            guard let token = await authManager.getAccessToken() else {
                return
            }

            let service = GoogleHealthService()
            let result = await syncSingleType(type, token: token, service: service)

            if let index = syncResults.firstIndex(where: { $0.dataType == type }) {
                syncResults[index] = result
            } else {
                syncResults.append(result)
            }
        }
    }

    private func syncSingleType(_ type: HealthDataType, token: String, service: GoogleHealthService) async -> SyncTypeResult {
        do {
            let count: Int
            switch type {
            case .steps:
                let records = try await service.fetchSteps(token: token, from: startDate, to: endDate)
                try await healthKitManager.saveSteps(records)
                count = records.count
            case .heartRate:
                let records = try await service.fetchHeartRate(token: token, from: startDate, to: endDate)
                try await healthKitManager.saveHeartRate(records)
                count = records.count
            case .sleep:
                let records = try await service.fetchSleep(token: token, from: startDate, to: endDate)
                try await healthKitManager.saveSleep(records)
                count = records.count
            case .weight:
                let records = try await service.fetchWeight(token: token, from: startDate, to: endDate)
                try await healthKitManager.saveWeight(records)
                count = records.count
            case .activeCalories:
                let records = try await service.fetchActiveCalories(token: token, from: startDate, to: endDate)
                try await healthKitManager.saveCalories(records)
                count = records.count
            }
            return SyncTypeResult(dataType: type, recordCount: count, error: nil)
        } catch is CancellationError {
            return SyncTypeResult(dataType: type, recordCount: 0, error: "Cancelled")
        } catch {
            return SyncTypeResult(dataType: type, recordCount: 0, error: error.localizedDescription)
        }
    }
}


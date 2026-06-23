import SwiftUI
import HealthKit

struct SettingsView: View {
    @Environment(GoogleAuthManager.self) private var authManager
    @Environment(HealthKitManager.self) private var healthKitManager

    @AppStorage("syncSteps") private var syncSteps = true
    @AppStorage("syncHeartRate") private var syncHeartRate = true
    @AppStorage("syncSleep") private var syncSleep = true
    @AppStorage("syncWeight") private var syncWeight = true
    @AppStorage("syncActiveCalories") private var syncActiveCalories = true

    private func binding(for type: HealthDataType) -> Binding<Bool> {
        switch type {
        case .steps:
            return $syncSteps
        case .heartRate:
            return $syncHeartRate
        case .sleep:
            return $syncSleep
        case .weight:
            return $syncWeight
        case .activeCalories:
            return $syncActiveCalories
        }
    }

    var body: some View {
        NavigationStack {
            List {
                googleAccountSection
                appleHealthSection
                privacySection
                aboutSection
            }
            .navigationTitle("Settings")
        }
    }

    // MARK: - Google Account

    private var googleAccountSection: some View {
        Section("Google Account") {
            if authManager.isSignedIn {
                if !authManager.userEmail.isEmpty {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .foregroundStyle(.blue)
                        Text(authManager.userEmail)
                    }
                }

                Button("Sign Out", role: .destructive) {
                    authManager.signOut()
                }
            } else {
                Button {
                    authManager.signIn()
                } label: {
                    HStack {
                        Image(systemName: "person.circle")
                        Text("Sign In")
                    }
                }
            }
        }
    }

    // MARK: - Apple Health

    private var appleHealthSection: some View {
        Section {
            ForEach(HealthDataType.allCases) { type in
                Toggle(isOn: binding(for: type)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(type.displayName)
                            .font(.body)
                        authorizationStatusLabel(for: type)
                    }
                }
            }

            Button {
                openHealthApp()
            } label: {
                HStack {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.red)
                    Text("Open Health Settings")
                }
            }
        } header: {
            Text("Apple Health Sync Settings")
        } footer: {
            Text("Enable/disable syncing for each metric. Write authorization status is shown under the name.")
        }
    }

    @ViewBuilder
    private func authorizationStatusLabel(for type: HealthDataType) -> some View {
        let status = healthKitManager.writeAuthorizationStatus(for: type)
        switch status {
        case .sharingAuthorized:
            Label("Allowed", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)
        case .sharingDenied:
            Label("Denied", systemImage: "xmark.circle.fill")
                .foregroundStyle(.red)
                .font(.caption)
        default:
            Label("Not Set", systemImage: "questionmark.circle.fill")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }

    private func openHealthApp() {
        guard let url = URL(string: "x-apple-health://") else { return }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {
        Section("Privacy") {
            Label {
                Text("Exported files contain personal health data. Share them only through trusted channels.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } icon: {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(.blue)
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("App")
                Spacer()
                Text("HealthSync")
                    .foregroundStyle(.secondary)
            }

            HStack {
                Text("Version")
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

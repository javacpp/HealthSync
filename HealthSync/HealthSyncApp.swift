import SwiftUI
import GoogleSignIn

@main
struct HealthSyncApp: App {
    @State private var authManager = GoogleAuthManager()
    @State private var healthKitManager = HealthKitManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(authManager)
                .environment(healthKitManager)
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
                .task {
                    await healthKitManager.requestAuthorization()
                }
        }
    }
}

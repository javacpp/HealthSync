import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Sync", systemImage: "arrow.triangle.2.circlepath") {
                SyncView()
            }

            Tab("Export", systemImage: "square.and.arrow.up") {
                ExportView()
            }

            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
        .tint(.blue)
    }
}

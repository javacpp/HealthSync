import SwiftUI

// MARK: - ShareSheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - ExportView

struct ExportView: View {
    @Environment(HealthKitManager.self) private var healthKitManager
    @Environment(GoogleAuthManager.self) private var authManager

    @State private var selectedTypes: Set<HealthDataType> = Set(HealthDataType.allCases)
    @State private var startDate = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
    @State private var endDate = Date.now
    @State private var exportFormat: ExportFormat = .csv
    @State private var isExporting = false
    @State private var exportedURLs: [URL] = []
    @State private var showShareSheet = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                dataTypesSection
                dateRangeSection
                formatSection
                exportSection
            }
            .navigationTitle("Export")
            .alert("Export Error", isPresented: showErrorBinding) {
                Button("OK", role: .cancel) {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "An unknown error occurred.")
            }
            .sheet(isPresented: $showShareSheet) {
                ShareSheet(items: exportedURLs.map { $0 as Any })
            }
        }
    }

    private var showErrorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    // MARK: - Data Types Section

    private var dataTypesSection: some View {
        Section("Data Types") {
            ForEach(HealthDataType.allCases) { type in
                Toggle(type.displayName, isOn: Binding(
                    get: { selectedTypes.contains(type) },
                    set: { isOn in
                        if isOn {
                            selectedTypes.insert(type)
                        } else {
                            selectedTypes.remove(type)
                        }
                    }
                ))
            }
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

    // MARK: - Format Section

    private var formatSection: some View {
        Section("Format") {
            Picker("Format", selection: $exportFormat) {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Text(format.rawValue.uppercased()).tag(format)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - Export Section

    private var exportSection: some View {
        Section {
            Button {
                performExport()
            } label: {
                HStack {
                    if isExporting {
                        ProgressView()
                            .padding(.trailing, 4)
                    } else {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Text("Export & Share")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isExporting || selectedTypes.isEmpty)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
    }

    // MARK: - Export Logic

    private func performExport() {
        isExporting = true

        Task {
            defer { isExporting = false }

            do {
                let exportManager = ExportManager()

                let urls: [URL]
                switch exportFormat {
                case .csv:
                    urls = try await exportManager.exportToCSV(types: selectedTypes, from: startDate, to: endDate, healthKitManager: healthKitManager)
                case .json:
                    guard let token = await authManager.getAccessToken() else {
                        errorMessage = "Not signed in to Google. Please sign in first."
                        return
                    }
                    let service = GoogleHealthService()
                    let url = try await exportManager.exportToJSON(
                        types: selectedTypes,
                        from: startDate,
                        to: endDate,
                        googleHealthService: service,
                        token: token
                    )
                    urls = [url]
                }

                exportedURLs = urls
                showShareSheet = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

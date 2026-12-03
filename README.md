# HealthSync

HealthSync is an iOS application designed to synchronize and export health data between Apple HealthKit and the Google Health API. It provides a clean, user-friendly interface to manage and bridge your health metrics across platforms.

## Features

- **Google Sign-In & Authentication**: Secure OAuth 2.0 integration to authenticate with your Google account.
- **Bi-directional Health Sync**: Syncs major health metrics between HealthKit and Google Health, including:
  - Steps
  - Heart Rate
  - Sleep Sessions
  - Weight
  - Active Calories
- **Data Exporting**: Export your health records to local files for backup or custom analysis.
- **Configuration-Driven Design**: Safe configuration structure using `.xcconfig` files to easily customize keys and settings without leaking them.

---

## Setup Instructions

Follow these steps to configure and run the project locally after cloning:

### 1. Configure Build Settings (`Config.xcconfig`)

The project uses a configuration settings file to manage credentials and bundle identifiers.

1. Locate `Config.xcconfig.template` in the root directory.
2. Duplicate the file and rename it to `Config.xcconfig`:
   ```bash
   cp Config.xcconfig.template Config.xcconfig
   ```
3. Open `Config.xcconfig` and fill in your custom values:
   - **`DEVELOPMENT_TEAM`**: Your 10-character Apple Developer Team ID (found in the Apple Developer Portal).
   - **`PRODUCT_BUNDLE_IDENTIFIER`**: A unique bundle ID for your application (e.g., `com.yourname.HealthSync`).
   - **`GOOGLE_CLIENT_ID`**: Your Google OAuth 2.0 Client ID (from the Google Cloud Console).
   - **`GOOGLE_URL_SCHEME`**: Your reversed Google OAuth Client ID (e.g., `com.googleusercontent.apps.xxxxxx`).

### 2. Configure Google Cloud Console

To authenticate with Google Sign-In:
1. Go to the [Google Cloud Console](https://console.cloud.google.com/).
2. Create or select a project.
3. Enable the **Google Health API** (if applicable) and configure the **OAuth consent screen**.
4. Create an **OAuth 2.0 Client ID** of type **iOS**.
5. Set the **Bundle ID** to match the `PRODUCT_BUNDLE_IDENTIFIER` you defined in your `Config.xcconfig`.

### 3. Open and Run in Xcode

1. Open `HealthSync.xcodeproj` in Xcode (requires Xcode 16+).
2. Xcode will automatically resolve package dependencies (e.g., Google Sign-In SDK).
3. Select your target simulator or a physical iOS device.
4. Click **Run** (or press `Cmd + R`) to build and run the app.

---

## Project Structure

- `HealthSync/Services`: Core business logic including managers for HealthKit (`HealthKitManager`), Google Auth (`GoogleAuthManager`), Google Health API communication (`GoogleHealthService`), and exports (`ExportManager`).
- `HealthSync/Views`: SwiftUI user interface components (`SyncView`, `ExportView`, `SettingsView`).
- `HealthSync/Models`: Decodable types matching HealthKit and Google Health API data representations.

---

## License

This project is licensed under the **PolyForm Noncommercial License 1.0.0** — see the [LICENSE](LICENSE) file for details.

- **Personal & non-commercial use** is permitted free of charge.
- **Commercial / business use** is not permitted under this license. To inquire about a paid commercial license, please contact Dustin Wang via [LinkedIn](https://www.linkedin.com/in/dustin-wang-759b96159/) or open an issue on [GitHub](https://github.com/javacpp/HealthSync/issues).

# Seismic Monitoring Mobile App: AI Context Document

This file describes the whole codebase so an AI assistant can work on it without first reading every file. It reflects branch `add-test-sanji-home-text` as read on 2026-12-08. If this file and the code disagree, the code wins.

---

## 1. What the app is

- **Name:** Seismic Monitoring (package `seismic_app`, version `1.0.0+1`). A capstone project.
- **Type:** Flutter app (Dart SDK `^3.11.1`). Android is the real target. iOS, web, Windows, macOS and Linux folders are Flutter scaffolding.
- **Purpose:** Show live accelerometer readings from a seismic sensor (MPU6050), classify their strength, raise local alerts, keep history, and let administrators publish public announcements.
- **Companion:** a separate web dashboard (https://github.com/Dxphilzzzz/Seismic-web) that shares the Firebase Realtime Database `/readings` path and schema.
- **Data source update (2026-12-14):** the sensor is now an Orange Pi One + ADXL355 node (`SIM/` folder), replacing the ESP32 + MPU6050. Same `/readings` records (one every 2 s, key = epoch ms), so this app needs no change. Its account comes from `tools/admin_bootstrap/bootstrap-sensor.cjs`. See `FIREBASE_CONTRACT.md` (copy in every repo).
- **Backend:** Firebase Authentication and Realtime Database. There is no custom server. The sensor firmware is not in this repository.

### Two run modes

The mode is decided once at startup by `FirebaseConfiguration.isConfigured`, which is true only when all Firebase `--dart-define` values are present.

| | Mock mode (no defines) | Firebase mode |
|---|---|---|
| Sensor source | `MockSensorService` (random data every 1.5 s) | `FirebaseSensorService` (`/readings`) |
| Source label | `Local demo stream` | `Firebase /readings` |
| "Demo" earthquake switch | Shown | Hidden |
| Battery / solar values | Fake values | Unavailable (`--`) |
| Announcements and admin | Placeholder messages | Working |

---

## 2. Folder structure

```
Seismic_App/
├── lib/                                  All application Dart code
│   ├── main.dart                         Entry point and dependency wiring
│   ├── core/
│   │   ├── constants/ui_constants.dart
│   │   ├── firebase/firebase_configuration.dart
│   │   ├── providers/seismic_provider.dart   Central state and alert logic
│   │   └── theme/
│   │       ├── app_colors.dart
│   │       └── app_theme.dart
│   ├── models/
│   │   ├── announcement.dart
│   │   ├── seismic_data.dart
│   │   └── system_health.dart
│   ├── services/
│   │   ├── sensor_service.dart           Interface
│   │   ├── firebase_sensor_service.dart
│   │   ├── mock_sensor_service.dart
│   │   ├── storage_service.dart          Hive local cache
│   │   ├── notification_service.dart
│   │   ├── audio_service.dart
│   │   ├── admin_auth_service.dart
│   │   └── announcement_service.dart
│   ├── shared/widgets/
│   │   ├── bottom_nav_bar.dart           MainNavigation (4 tabs)
│   │   └── custom_card.dart
│   └── features/
│       ├── dashboard/
│       │   ├── screens/dashboard_screen.dart
│       │   └── widgets/
│       │       ├── alert_status_panel.dart
│       │       ├── metrics_grid.dart
│       │       ├── time_pattern_panel.dart
│       │       ├── decision_logic_panel.dart
│       │       ├── sensor_status_panel.dart
│       │       └── solar_battery_panel.dart
│       ├── analytics/screens/analytics_screen.dart
│       ├── history/screens/history_screen.dart
│       ├── system/screens/system_screen.dart
│       ├── announcements/
│       │   ├── screens/public_announcements_screen.dart
│       │   └── widgets/announcement_feed.dart
│       └── admin/screens/
│           ├── admin_login_screen.dart
│           ├── admin_home_screen.dart
│           ├── admin_dashboard_screen.dart       (class AdminAnnouncementsScreen)
│           ├── admin_announcement_logs_screen.dart
│           └── admin_sensor_status_screen.dart
├── test/                                 Unit and widget tests
├── tools/admin_bootstrap/                Node scripts that grant the admin claim
├── database.rules.json                   Realtime Database security rules
├── firebase.json                         Rules path and emulator ports
├── pubspec.yaml                          Dependencies
├── analysis_options.yaml                 flutter_lints; excludes platform folders
├── .vscode/launch.json                   Launch with firebase.env.json
├── README.md                             Setup instructions
└── android/ ios/ web/ windows/ macos/ linux/    Platform runners
```

Pattern: feature-first UI under `features/`, shared logic in `core/`, `models/` and `services/`. State management is `provider` with a single `ChangeNotifier`.

---

## 3. Architecture and data flow

### 3.1 Startup (`lib/main.dart`)

1. `WidgetsFlutterBinding.ensureInitialized()`.
2. If Firebase is configured: `Firebase.initializeApp(...)`, then `FirebaseConfiguration.configureEmulators()`.
3. `StorageService.init()` opens the Hive box.
4. `NotificationService.init()`.
5. Pick `FirebaseSensorService()` or `MockSensorService()` as the `SensorService`.
6. `runApp` with `MultiProvider` supplying `SeismicProvider(sensorService)`.
7. `SeismicMonitoringApp` → `MaterialApp` (light theme) → `MainNavigation`.

`ChangeNotifierProvider` is lazy, so `SeismicProvider` is created when a widget first reads it, which is on the first dashboard build.

### 3.2 Sensor reading pipeline

```
Sensor hardware ──writes──► Firebase RTDB /readings/{id}      (Mock mode: Timer, 1.5 s)
                                   │ onChildAdded (last 500, ordered by key)
                                   ▼
                     SensorService implementation
        seismicStream │ healthStream │ availabilityStream │ errorStream
                                   ▼
                            SeismicProvider
             1. replace any reading with the same id, append, sort by time
             2. trim in-memory history to 500
             3. currentData = newest by timestamp
             4. StorageService.saveSeismicData()  ──► Hive box (cap 1000)
             5. _analyzeTrend()
             6. _checkThresholds() ──► NotificationService + AudioService
             7. notifyListeners()
                                   ▼
                  Consumer<SeismicProvider> widgets rebuild
```

On startup the provider first loads cached readings from Hive (newest 500, levels recomputed from intensity), so the UI has data before the stream delivers anything.

### 3.3 Announcement flow (does not go through `SeismicProvider`)

```
Admin editor dialog ─► AnnouncementService.save()/delete()
                       └─ one atomic multi-path update():
                            announcements/{id}      (write, or null to delete)
                            announcementLogs/{logId} (append audit entry)
RTDB ─► watchPublicAnnouncements() ─► AnnouncementFeed (StreamBuilder)
     ─► watchAllAnnouncements()    ─► AdminAnnouncementsScreen
     ─► watchAnnouncementLogs()    ─► AdminAnnouncementLogsScreen
```

### 3.4 Admin auth flow

```
System tab ─► AdminLoginScreen ─► AdminAuthService.signIn()
   (Firebase email/password) ─► verifyCurrentAdmin()
       force-refresh ID token; require custom claim admin == true, else sign out and throw
   ─► pushReplacement AdminHomeScreen (verifies again in initState)
```

---

## 4. Core domain rules

### 4.1 Classification (`classifyIntensity` in `lib/models/seismic_data.dart`)

`intensity` is the sensor's `magnitude` value, displayed as m/s². It is not Richter magnitude or PEIS intensity.

| Intensity | `AlertLevel` | UI label | Colour |
|---|---|---|---|
| < 10.5 | `normal` | WEAK | green |
| 10.5 to < 12 | `moderate` | MODERATE | yellow |
| ≥ 12 | `critical` | STRONG | red |

The enum also has `high`, but `classifyIntensity` never returns it.

**The thresholds are hard-coded in several places.** Change all of them together: `seismic_data.dart` (classification), `seismic_provider.dart` (`_analyzeTrend`), `alert_status_panel.dart` (range labels), `time_pattern_panel.dart` (chart lines and caption), `decision_logic_panel.dart`, `mock_sensor_service.dart` (generated ranges), `test/seismic_data_test.dart`. The web dashboard is meant to use the same values.

### 4.2 Trend (`SeismicProvider._analyzeTrend`)

Needs at least 5 readings. Counts how many of the last 4 consecutive steps went up.

- `Dangerous`: at least 3 rises and current intensity ≥ 12.
- `Rising`: at least 2 rises and current intensity ≥ 10.5.
- `Stable`: otherwise.

### 4.3 Alerts (`SeismicProvider._checkThresholds`)

- A `moderate`, `high` or `critical` reading while no alert is active sets `isAlertActive = true`, shows a local notification and calls `AudioService.playSiren()`.
- A `normal` reading clears the alert and calls `stopSiren()`.
- Moving from moderate to critical during an active alert does not notify again.
- Notification text: moderate → "WARNING"; high → "PRE-ALERT WARNING"; critical → "CRITICAL SEISMIC ALERT".

### 4.4 Sensor availability (`FirebaseSensorService`)

Online means Firebase `.info/connected` is true **and** the newest reading's timestamp is between 0 and 60 seconds old. Rechecked every 10 seconds. A sensor clock that runs ahead of the phone gives a negative age and shows as offline.

---

## 5. File-by-file reference

### 5.1 Entry and core

**`lib/main.dart`**: `main()` and `SeismicMonitoringApp`. See 3.1.

**`lib/core/firebase/firebase_configuration.dart`**: `FirebaseConfiguration`, all compile-time settings (see section 8). `isConfigured`, `options`, and `configureEmulators()` (Auth on 9099, Database on 9000). Emulator mode throws unless the project ID starts with `demo-` and the host is `localhost`, `127.0.0.1` or `10.0.2.2`.

**`lib/core/providers/seismic_provider.dart`**: `SeismicProvider with ChangeNotifier`, the single source of truth for sensor state.

| Getter | Meaning |
|---|---|
| `historicalData` | `List<SeismicData>`, oldest to newest, max 500 |
| `currentData` | Newest reading or null |
| `currentHealth` | `SystemHealth?` (null in Firebase mode) |
| `isSensorAvailable` | Online flag |
| `sensorError` | Last error text, cleared by the next good reading |
| `isAlertActive` | Alert latch |
| `trendStatus` | `'Stable'`, `'Rising'`, `'Dangerous'` |
| `isSimulating`, `supportsSimulation` | Demo mode |
| `sensorSource` | Source label |

Methods: `toggleEarthquakeSimulation(bool)`, `dismissAlert()`, `dispose()` (cancels subscriptions, stops the service).

**`lib/core/theme/app_colors.dart`**: `AppColors`: `background`, `surface`, `primaryText`, `secondaryText`, `normalGreen`, `warningYellow`, `preAlertOrange`, `criticalRed`, `primaryBlue`, `border`, `cardMuted`.

**`lib/core/theme/app_theme.dart`**: `AppTheme.lightTheme`: card, app bar and bottom nav styling, Inter font via `google_fonts`. Light theme only.

**`lib/core/constants/ui_constants.dart`**: `UiConstants`: padding 16 / 8 / 24, card radius 16, badge radius 8.

### 5.2 Models

**`lib/models/seismic_data.dart`**
- `enum AlertLevel { normal, moderate, high, critical }`, `classifyIntensity(double)`.
- `SeismicData`: `id`, `timestamp` (DateTime), `x`, `y`, `z`, `intensity`, `level`.
- `SeismicData.fromRealtimeDatabase(id, value)`: validates `magnitude`, `x`, `y`, `z`, `status` (`WEAK`/`MODERATE`/`STRONG`), `timestamp`; throws `FormatException`. Timestamps below 10,000,000,000 are treated as seconds, otherwise milliseconds. The incoming `status` is validated and then ignored; `level` is recomputed.
- `SeismicDataAdapter` (Hive `typeId = 0`), written by hand. Field order is id, timestamp ms, x, y, z, intensity, level index. Changing fields or enum order breaks cached data.

**`lib/models/announcement.dart`**
- `Announcement`: `id`, `title`, `message`, `published`, `createdAt`, `updatedAt` (epoch ms). `fromData` validates and throws `FormatException`.
- `AnnouncementDraft`: `title`, `message`, `published` (editor output).
- `AnnouncementLog`: `id`, `announcementId`, `title`, `action` (`created`, `updated`, `published`, `unpublished`, `deleted`), `actorUid`, `actorEmail`, `timestamp`.

**`lib/models/system_health.dart`**: `SystemHealth`: `batteryPercentage`, `isCharging`, `solarInputPower` (watts).

### 5.3 Services

**`sensor_service.dart`**: `abstract interface class SensorService` with `seismicStream`, `healthStream`, `availabilityStream`, `errorStream`, `supportsSimulation`, `sourceLabel`, `start()`, `stop()`, `toggleEarthquakeSimulation(bool)`. Add a new data source by implementing this and selecting it in `main.dart`.

**`firebase_sensor_service.dart`**: Listens to `readingsPath` with `orderByKey().limitToLast(500).onChildAdded`, and to `.info/connected`. Bad records go to `errorStream`. `healthStream` is empty. Asking it to simulate throws `UnsupportedError`. Only new children are observed, not edits or deletions.

**`mock_sensor_service.dart`**: Every 1.5 s emits a UUID-keyed reading. Normal: 0.1 to 1.1, with a 5% chance of 10.5 to 12.5. Simulated earthquake: 12.5 to 18. Also emits fake health (battery about 84 to 86%, solar 15 to 20 W).

**`storage_service.dart`**: Static. Hive box `seismic_data_box`: `init()`, `getBox()`, `saveSeismicData()` (keyed by id; deletes the first key when over 1000), `getHistoricalData()` (sorted by time).

**`notification_service.dart`**: Static wrapper for `flutter_local_notifications`. Android settings only. Channel `seismic_alert_channel` ("Seismic Alerts"), max importance, fixed notification id 0 so new alerts replace old ones. Notifications are local, not push, so they only fire while the app process is running.

**`audio_service.dart`**: `playSiren()` / `stopSiren()`. `playSiren()` currently only prints a log line.

**`admin_auth_service.dart`**: `signIn`, `verifyCurrentAdmin`, `signOut`, and `AdminAccessDeniedException`.

**`announcement_service.dart`**
- `watchPublicAnnouncements()`: query `published == true`, newest `updatedAt` first.
- `watchAllAnnouncements()`: all, newest first (admin only by rules).
- `watchAnnouncementLogs({announcementId})`: last 200 by timestamp, or all for one announcement; newest first.
- `save(draft, {existing})`: trims text, keeps `createdAt`, picks the log action. New published → `published`; new draft → `created`; visibility changed → `published`/`unpublished`; otherwise `updated`.
- `delete(announcement)`: removes it and logs `deleted`.

### 5.4 Shared widgets

**`bottom_nav_bar.dart`**: `MainNavigation`, an `IndexedStack` (tabs keep their state) with: **Dashboard**, **Analytics**, **Events** (`HistoryScreen`), **System**. Navigation elsewhere uses `Navigator.push` with `MaterialPageRoute`; there are no named routes.

**`custom_card.dart`**: `CustomCard(child, padding?, onTap?)`.

### 5.5 Dashboard feature

**`dashboard_screen.dart`**: App bar "SEISMIC MONITORING / Reports", a LIVE/WAITING badge and the Demo switch (mock mode). Body order: headings, a placeholder `test sanji` text, a location dropdown (`Mati`, `Banaybanay` default, `Lupon`), `AnnouncementFeed(limit: 3)`, `AlertStatusPanel`, `MetricsGrid`, `TimePatternPanel`, `DecisionLogicPanel`. The location is local widget state and filters nothing.

**`alert_status_panel.dart`**: Status banner ("SYSTEM NORMAL", "MODERATE INTENSITY", "STRONG INTENSITY"), current value, and the three threshold chips.

**`metrics_grid.dart`**: Six cards: current magnitude, current intensity label, peak magnitude, total events (really the number of readings in memory, max 500), last update time and date, system health (ONLINE only if `currentHealth` is non-null). Columns: 2, 3 (width ≥ 560), 6 (≥ 900).

**`time_pattern_panel.dart`**: "Live Seismograph" `fl_chart` line chart with a selectable window of 1, 5, 10 (default) or 30 minutes. The window ends at the newest reading, not the current time. Dashed lines at 10.5 and 12. Y max is at least 13. The caption shows reading count and trend.

**`decision_logic_panel.dart`**: Visual three steps (Input Signals → Pattern Analysis → Trend Detection). Shows "RESULT: SIREN ACTIVATED" while an alert is active. Display only; the real logic is in the provider.

**`sensor_status_panel.dart`**: Rows for "MPU6050 accelerometer" and "Data stream" based on `isSensorAvailable`. Used on System and admin Sensor status, not on the dashboard.

**`solar_battery_panel.dart`**: Battery % and solar W cards, `--` when there is no health data. Used on System and admin Sensor status.

### 5.6 Other screens

**`analytics_screen.dart`**: From the in-memory history: average, peak, lowest, readings in the last 24 h, readings in the last hour, most frequent level, a trend badge, and an X/Y/Z line chart of the last 100 samples.

**`history_screen.dart`**: "Event log", newest first, filter ALL/WEAK/MODERATE/STRONG. The download icon copies all in-memory readings (not only filtered ones) to the clipboard as CSV: `Timestamp,Magnitude,Status,X,Y,Z` (UTC ISO 8601). No file is written.

**`system_screen.dart`**: "System Health": Administrator login button, `SolarBatteryPanel`, `SensorStatusPanel`.

**`public_announcements_screen.dart`**: Full list using `AnnouncementFeed(showHeader: false)`.

**`announcement_feed.dart`**: `AnnouncementFeed({limit, showHeader})`. StreamBuilder over public announcements with loading, error and empty states, and a "View all" button.

### 5.7 Admin screens

**`admin_login_screen.dart`**: Email (prefilled with `defaultAdminEmail`) and password form; shows setup guidance when Firebase is not configured.

**`admin_home_screen.dart`**: Re-verifies the admin claim, shows a live sensor summary, sign-out, and cards for Analytics, Events, Announcements, Announcement logs, Sensor status. Analytics and Events reuse the public screens.

**`admin_dashboard_screen.dart`**: Contains `AdminAnnouncementsScreen` (note the filename mismatch) and a private editor dialog. List with history, edit and delete actions; title max 120, message max 2000; "Visible to the public" defaults to on.

**`admin_announcement_logs_screen.dart`**: Audit list, for all announcements or one `announcementId`.

**`admin_sensor_status_screen.dart`**: Online state, latest reading, source, errors, then `SolarBatteryPanel` and `SensorStatusPanel`.

---

## 6. Database schema and security rules

```
/readings/{readingId}
    magnitude : number
    status    : "WEAK" | "MODERATE" | "STRONG"
    x, y, z   : number
    timestamp : number > 0        (seconds or milliseconds)

/announcements/{announcementId}
    title     : string, 1..120
    message   : string, 1..2000
    published : boolean
    createdAt : number            (cannot change after creation)
    updatedAt : number

/announcementLogs/{logId}
    announcementId, title, action, actorUid, actorEmail, timestamp

/sensors/{sensorId}            (added and published 2026-12-14)
    name, lastSeen, online, batteryVoltage, solarVoltage, firmware
```

| Path | Read | Write |
|---|---|---|
| `readings` | Anyone | Auth with custom claim `sensor: true`; no deletes |
| `announcements` | Admin; public only via `orderByChild('published').equalTo(true)` or a single published item | Admin |
| `announcementLogs` | Admin | Admin, create only, `actorUid` must be the caller |
| `sensors` | Anyone | Auth with custom claim `sensor: true` (node heartbeat) |

Records must have exactly the listed fields. Adding a field requires updating `database.rules.json`, the model, and the writer (for readings, also the firmware and web dashboard). `tools/admin_bootstrap/bootstrap-sensor.cjs` grants the `sensor` claim (added 2026-12-14).

**Warning (2026-12-14):** the rules deployed in the console are NOT this file (the web app also writes `/activityLogs`, `/alerts` and a different announcement format). Merge before deploying; see `FIREBASE_CONTRACT.md`.

---

## 7. Admin tooling (`tools/admin_bootstrap/`)

Node scripts using `firebase-admin`.

- `npm run bootstrap` (`bootstrap-admin.cjs`): needs `FIREBASE_PROJECT_ID` and Application Default Credentials. Creates the admin user if missing (`DEFAULT_ADMIN_EMAIL`, default `admin@seismic.app`; `DEFAULT_ADMIN_PASSWORD` for new accounts) and sets `admin: true`.
- `npm run seed:emulator` (`seed-emulator-admin.cjs`): emulator only; creates a fixed test admin (credentials are in the script and README).
- `npm run bootstrap:sensor` (`bootstrap-sensor.cjs`, added 2026-12-14): creates the seismic node's account (`SENSOR_EMAIL`, default `sensor-banaybanay-01@seismic.app`) with `sensor: true`. It refuses an account that has `admin`. A new password (or `--reset-password`) is generated and printed once, unless `SENSOR_PASSWORD` is set. Needs `GOOGLE_APPLICATION_CREDENTIALS` as well as `FIREBASE_PROJECT_ID`.
- `npm run prune:readings` (`prune-readings.cjs`, added 2026-12-14): deletes `/readings` children whose 13-digit epoch-ms key is older than `KEEP_DAYS` (default 14), 500 per request. `--dry-run` only counts. Also needs `FIREBASE_DATABASE_URL`.

---

## 8. Configuration, build, run

| `--dart-define` | Purpose | Default |
|---|---|---|
| `FIREBASE_API_KEY` | Required for Firebase mode | empty |
| `FIREBASE_APP_ID` | Required | empty |
| `FIREBASE_MESSAGING_SENDER_ID` | Required | empty |
| `FIREBASE_PROJECT_ID` | Required | empty |
| `FIREBASE_DATABASE_URL` | Required | empty |
| `FIREBASE_READINGS_PATH` | Readings node | `readings` |
| `DEFAULT_ADMIN_EMAIL` | Login prefill | `admin@seismic.app` (emulator: `test-admin@seismic.local`) |
| `USE_FIREBASE_EMULATORS` | Use local emulators | `false` |
| `FIREBASE_EMULATOR_HOST` | Emulator host (`10.0.2.2` from an Android emulator) | `127.0.0.1` |

```bash
flutter pub get
flutter run                                                  # mock mode
flutter run --dart-define-from-file=firebase.env.json        # Firebase mode
firebase emulators:start --only auth,database --project demo-seismic-app
flutter analyze
flutter test
```

`firebase.env.json`, `firebase.emulator.env.json` and `google-services.json` are git-ignored. Never commit credentials.

**Android:** application ID `com.example.seismic_app`, Java 17, core library desugaring on, release builds signed with debug keys. `android/app/build.gradle.kts` applies the `com.google.gms.google-services` plugin, which normally requires `android/app/google-services.json` even for mock mode.

### Main dependencies

`provider` (state), `firebase_core` / `firebase_auth` / `firebase_database`, `hive` + `hive_flutter` (cache), `fl_chart` (charts), `flutter_local_notifications`, `audioplayers`, `google_fonts`, `uuid`, `material_ui`.

`cupertino_icons`, `lucide_icons`, `flutter_lucide` and `path_provider` are declared but not imported by the app code.

---

## 9. Tests (`test/`)

| File | Covers |
|---|---|
| `seismic_data_test.dart` | Thresholds, reading parsing, invalid status |
| `announcement_test.dart` | `Announcement` and `AnnouncementLog` parsing |
| `admin_login_test.dart` | Setup message when Firebase is not configured |
| `widget_test.dart` | App renders the dashboard with a mock service and temporary Hive box |
| `debug_test.dart` | Ad-hoc small-screen layout diagnostic; pumps screens without a provider and overrides `FlutterError.onError`. Not a meaningful regression test |

The tests were not run while writing this document.

---

## 10. Known limitations and pitfalls

Found by reading the code; none were reproduced on a device.

1. **No audible siren.** `playSiren()` only prints, and no audio asset is declared, although the UI says "SIREN ACTIVATED".
2. **Old readings can raise alerts.** On startup Firebase replays up to 500 existing readings and each passes through `_checkThresholds`, regardless of age.
3. **"System health" card in Firebase mode** always shows WAITING / "Sensor not detected", even when the sensor is online, because there is no health data.
4. **Mock and live data share one Hive box**, so mock readings stay in history after switching to Firebase mode.
5. **Cache pruning is not truly oldest-first** for mock data: it deletes the first Hive key, and UUID keys are random.
6. **`dismissAlert()` has no UI caller.**
7. **Location dropdown is cosmetic.** Readings have no location field.
8. **Placeholder text `test sanji`** is on the dashboard. It is the only source difference from `main`.
9. **Notification permission is never requested** at runtime, which Android 13+ requires. Only Android notification settings are provided.
10. **`google-services.json` is absent from this checkout** while the Gradle plugin is applied, so an Android build here is expected to fail until the file is added. Dart code takes its Firebase options from `--dart-define`, not from this file.

---

## 11. Conventions for AI assistants

- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Use relative imports inside `lib/`.
- Put new UI in `lib/features/<feature>/screens|widgets/`; reusable widgets in `lib/shared/widgets/`.
- Read sensor state through `Consumer<SeismicProvider>`; keep alert and history logic in the provider.
- Keep data access in `services/`, and check `FirebaseConfiguration.isConfigured` before touching Firebase.
- Use `AppColors` and `UiConstants`.
- Validate database data in model factories and throw `FormatException`.
- Make announcement changes and their audit log entry in one `update()` call.
- Never set `admin` or `sensor` claims from the app.
- Do not hand-edit `generated_plugin_registrant.*`, `generated_plugins.cmake` or `GeneratedPluginRegistrant.swift`.

# Seismic Monitoring Mobile App: AI Context Document

This file describes the whole codebase so an AI assistant can work on it without first reading every file. Updated 2026-12-24 (PEIS, detected events, alarm, offline screen; demo mode removed). If this file and the code disagree, the code wins.

---

## 1. What the app is

- **Name:** Seismic Monitoring (package `seismic_app`, version `1.0.0+1`). A capstone project.
- **Type:** Flutter app (Dart SDK `^3.11.1`). Android is the real target. iOS, web, Windows, macOS and Linux folders are Flutter scaffolding.
- **Purpose:** Show live accelerometer readings from the seismic node (Orange Pi One + ADXL355), show the intensity (PEIS), sound an earthquake alarm, list the detected events, and let administrators publish public announcements.
- **Companion:** a separate web dashboard (https://github.com/Dxphilzzzz/Seismic-web) that shares the Firebase Realtime Database `/readings` path and schema.
- **Data source update (2026-12-14):** the sensor is now an Orange Pi One + ADXL355 node (`SIM/` folder), replacing the ESP32 + MPU6050. Same `/readings` records (one every 2 s, key = epoch ms), so the switch itself needed no app change. The node's account comes from `tools/admin_bootstrap/bootstrap-sensor.cjs`. See `FIREBASE_CONTRACT.md` (copy in every repo).
- **Backend:** Firebase Authentication and Realtime Database. There is no custom server. The sensor firmware is not in this repository.

### One data source, no demo mode

The app reads only Firebase. The demo mode, the mock sensor and the local cache of readings were removed (user decision 2026-12-18). `FirebaseConfiguration.isConfigured` is true when all Firebase `--dart-define` values are present; a build without them shows only the "The app is not set up" screen. Never add made-up data again; `test/fake_sensor.dart` is a test fixture only.

---

## 2. Folder structure

```
Seismic_App/
├── lib/
│   ├── main.dart                         Startup and providers
│   ├── core/
│   │   ├── firebase/firebase_configuration.dart
│   │   ├── providers/seismic_provider.dart   Live state: readings, events, LIVE/OFFLINE
│   │   ├── theme/  constants/
│   │   └── utils/  intensity.dart (PEIS, sustained rule), analytics.dart, format.dart
│   ├── i18n/app_texts.dart               Help texts + English / Bisaya / Filipino
│   ├── models/                           announcement.dart, seismic_data.dart (reading + event)
│   ├── services/                         sensor_service (interface), firebase_sensor_service,
│   │                                     notification_service, alarm_sound,
│   │                                     admin_auth_service, announcement_service
│   ├── shared/widgets/                   bottom_nav_bar, custom_card, stat_card, bantay, language_menu
│   └── features/
│       ├── alarm/                        alarm_controller (rules), alarm_overlay (full screen + notice)
│       ├── offline/offline_screen.dart   LiveOnly, OfflineView (what is broken), past records bar, SetupScreen
│       ├── help/help_sheet.dart          InfoButton, Help & terms
│       ├── dashboard/                    status_hero, kpi_grid, time_pattern_panel, sensor_status_panel
│       └── analytics/ history/ system/ announcements/ admin/
├── assets/                               i18n/texts.json and bantay/*.svg (GENERATED), audio/alarm.mp3
├── tools/gen_texts/                      node tools/gen_texts/gen.cjs → the generated assets
├── tools/admin_bootstrap/                Node scripts (admin + sensor accounts, prune)
├── test/                                 Unit and widget tests
└── database.rules.json, firebase.json, pubspec.yaml, android/ ios/ …
```

Feature-first UI under `features/`; state with `provider`. The texts and the mascot come from the node's dashboard (`SIM/web/ui`) and the web app: change them there (or `APP_*` in `gen.cjs`) and run the generator.

---

## 3. Architecture and data flow

### 3.1 Startup (`lib/main.dart`)

1. Load `assets/i18n/texts.json`; open Hive (only the chosen language is stored) and delete the old readings cache, which could hold demo readings.
2. If configured: `Firebase.initializeApp`, `FirebaseSensorService`, notifications (Android 13+ asks for permission).
3. `AlarmOverlay` wraps every page through `MaterialApp.builder`, so the alarm covers any page.

### 3.2 Readings and events

`FirebaseSensorService` listens to `/readings` (newest 500, `onChildAdded`), `/events` (newest 200), `.info/connected` and `.info/serverTimeOffset` → `SeismicProvider` (readings by time, events, LIVE/OFFLINE) → widgets and `AlarmController`.

### 3.3 Announcement flow (does not go through `SeismicProvider`)

```
Admin editor dialog ─► AnnouncementService.save()/delete()
                       └─ one atomic multi-path update():
                            announcements/{id}      (write, or null to delete)
                            announcementLogs/{logId} (append audit entry)
                            activityLogs/{activityId} (the web admin's log)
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

- **Intensity:** `peis(pga)` in `lib/core/utils/intensity.dart`, the same rule as the node and the web app. I–III green, IV–V yellow, VI+ red. The `magnitude` field is total acceleration incl. gravity, NOT an earthquake magnitude, and is shown only as a small technical value. The old 10.5 / 12 labels remain in the model (`classifyIntensity`) for the shared contract; the UI does not use them.
- **Alarm (`AlarmController`):** the 2 newest readings, at most 4.5 s apart, both PEIS IV+ → full-screen alarm, looping `alarm.mp3` on the phone's ALARM volume, vibration and a notification. Both PEIS III → a silent notice for 20 s. Only readings newer than the app's start and ≤ 30 s old count. It rises with the level, closes 60 s after the last qualifying reading; "I'm safe" closes it until a higher level or 2 minutes. No mute.
- **LIVE/OFFLINE:** connected, and the newest reading within 60 s. `SeismicProvider.status` (2026-12-26, same as the web's `useLiveStatus`) names the broken part: `internet` (this phone), `service` (Firebase does not answer or refuses), `sensor` (no new readings). `services/internet_check.dart` (HTTPS to Google's `generate_204`, only while offline, about every 5 s) tells the first two apart; the node's Wi-Fi without internet fails it. Offline: Dashboard and Analytics show `OfflineView` (device → server → sensor, "this app cannot warn you now", Try again, See past records); Event Log and System stay usable. "Connecting…" shows for up to 15 s at the start, 10 s after a lost and 5 s after a new connection. An open alarm survives a lost connection.
- **Clock:** ages use the server's clock (phone clock + `.info/serverTimeOffset`), so a wrong phone clock cannot silence the alarm.
- **Limit:** a fully closed app gives no alarm. That needs push messages (Firebase Cloud Messaging + a server).

---

## 5. Screens

- **Dashboard:** LIVE badge, language menu, Help; "Right now" card, four KPIs (Current Intensity, PGA, Strongest Event, System Health), **Live Seismograph** (2026-12-26: the node's real ~50 samples/s wave from `/wave`; All 3 by default since 2026-12-27, traces HNZ / HNN / HNE; `seismograph_panel.dart` + `trace_chart.dart`, a port of the node's TraceChart: Combined / All 3 / Z only, 1/2/5/10 min, drag, pinch, tap, double-tap; `WaveProvider` downloads only while it is on the screen, ~2.5 MB an hour), Shaking History (one PGA per 2 s, 1–15 min, lines at PEIS III and IV; this was the old "Live Seismograph" section), announcements.
- **Analytics:** average / peak / lowest PGA, events per 24 h and hour, most frequent event PEIS, X/Y/Z chart.
- **Events:** detected events from `/events`, filter by PEIS, copy as CSV.
- **System:** sensor status, administrator login.

### 5.7 Admin screens

**`admin_login_screen.dart`**: Username (prefilled `SIM` = `defaultAdminEmail`; an email also works) and password form with show/hide; shows setup guidance when Firebase is not configured.

**`admin_home_screen.dart`** (copies the node's own admin page since 2026-12-27; the node is the reference): re-verifies the admin claim, then location label, six KPI cards, **Node Status** (three cards from `/nodeAdmin`, `node_status_panel.dart`; no report for 100 s = UNREACHABLE, by server time) and cards for the pages: Node location, Specifications, Period comparison, Analytics, Events, Announcements, Activities. Analytics and Events reuse the public screens.

**Expected Shaking: Next 7 Days (2026-12-28, copies the node's dashboard):** `NextDaysCard` at the bottom of the Analytics tab and on the admin page `admin_estimator_screen.dart`; it replaced the Seismic Activity Outlook and the estimator form. The numbers are in `assets/model/shaking.json`, GENERATED by `SIM/tools/export_model.py`; the rules are in `lib/core/utils/shaking.dart` (keep in step with the node's `utils/shaking.js`). The range is the same for all 7 days on purpose (dates do not help: tested). Always a 3-level range and "Not a prediction"; never a daily chance or "danger"; never connected to the alarm.

**`admin_location_screen.dart`**: choose, add or remove the public location (`/locations`, shared with the website). **`admin_specs_screen.dart`**: the 11 expert requirements and key specs. Requirements with `live: true` change by themselves (2026-12-28): a live gap is NOT MET (a fault now), another gap stays GAP (known limitation), and without a report for 100 s the live ones show NO DATA, never PASS. **`admin_periods_screen.dart`**: day / month / year comparison. **`admin_activities_screen.dart`**: `/activityLogs` (admin actions from both apps).

Data: `models/node_report.dart` (parses the node's report), `models/node_place.dart`, `services/node_admin_service.dart`, `services/location_changes.dart` (twin of the web's `src/lib/locations.ts`).

**`admin_dashboard_screen.dart`**: Contains `AdminAnnouncementsScreen` (note the filename mismatch) and a private editor dialog. List with history, edit and delete actions; title max 120, message max 2000; Type (Information / Maintenance / Warning); "Visible to the public" defaults to on.

**`admin_announcement_logs_screen.dart`**: History of one announcement (opened from its card).

---

## 6. Database schema and security rules

```
/readings/{readingId}
    magnitude : number
    status    : "WEAK" | "MODERATE" | "STRONG"
    x, y, z   : number
    timestamp : number > 0        (seconds or milliseconds)
    pga       : number            (optional, gal; since 2026-12-18)

/events/{start}
    start, end, timestamp, pga, magnitude, status, x, y, z

/announcements/{announcementId}
    title     : string, 1..120
    message   : string, 1..2000
    tone      : "info" | "maintenance" | "warning"
    published, active : boolean   (always equal; shared format with the web app, see the contract)
    createdAt : number            (cannot change after creation)
    updatedAt : number
    createdBy : admin email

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
| `nodeAdmin` | Admin | Auth with custom claim `sensor: true` (the node) |
| `nodeLabel` | Anyone | Auth with custom claim `sensor: true` (the node) |
| `locations` | Anyone | Admin |
| `sensors` | Anyone | Auth with custom claim `sensor: true` (node heartbeat) |

Records must have exactly the listed fields. Adding a field requires updating `database.rules.json`, the model, and the writer (for readings, also the firmware and web dashboard). `tools/admin_bootstrap/bootstrap-sensor.cjs` grants the `sensor` claim (added 2026-12-14).

The deployed rules are this file (published 2026-12-14, `pga` and `/events` added 2026-12-18). It also covers `/activityLogs` and `/alerts`; see `FIREBASE_CONTRACT.md`.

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
flutter run --dart-define-from-file=firebase.env.json
flutter build apk --release --dart-define-from-file=firebase.env.json   # NEVER without the env file
firebase emulators:start --only auth,database --project demo-seismic-app
flutter analyze
flutter test
```

`firebase.env.json`, `firebase.emulator.env.json` and `google-services.json` are git-ignored. Never commit credentials.

**Android:** application ID `com.example.seismic_app`, Java 17, core library desugaring on, release builds signed with debug keys. `android/app/build.gradle.kts` applies the `com.google.gms.google-services` plugin, which normally requires `android/app/google-services.json` .

### Main dependencies

`provider` (state), `firebase_core` / `firebase_auth` / `firebase_database`, `hive` + `hive_flutter` (chosen language), `fl_chart` (charts), `flutter_local_notifications`, `audioplayers` (alarm), `flutter_svg` (Bantay), `material_ui`.

`cupertino_icons`, `lucide_icons`, `flutter_lucide`, `uuid` and `path_provider` are declared but not imported by the app code.

---

## 9. Tests (`test/`)

`intensity_test` (PEIS thresholds, pga and event parsing, analytics), `alarm_controller_test` (all alarm rules, wrong phone clock), `widget_test` (offline causes, past records, live, Help and alarm on a 320×568 phone in 3 languages), `seismic_data_test`, `announcement_test`, `admin_login_test`. `fake_sensor.dart` is the shared fixture.

---

## 10. Known limitations

1. No alarm when the app is fully closed (see 4).
2. The Bisaya and Filipino texts are drafts: a native speaker must check them.
3. (Fixed 2026-12-26: the web and mobile apps share one `/announcements` format, see `FIREBASE_CONTRACT.md`.)
4. Notifications are set up for Android; iOS shows only the alarm screen and sound.

---

## 11. Conventions for AI assistants

- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
- Use relative imports inside `lib/`.
- Put new UI in `lib/features/<feature>/screens|widgets/`; reusable widgets in `lib/shared/widgets/`.
- Read sensor state through `Consumer<SeismicProvider>`; alarm rules live in `AlarmController`.
- Keep data access in `services/`, and check `FirebaseConfiguration.isConfigured` before touching Firebase.
- Use `AppColors` and `UiConstants`.
- Validate database data in model factories and throw `FormatException`.
- Make announcement changes and their audit log entry in one `update()` call.
- Never set `admin` or `sensor` claims from the app.
- Do not hand-edit `generated_plugin_registrant.*`, `generated_plugins.cmake` or `GeneratedPluginRegistrant.swift`.

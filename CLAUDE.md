# Seismic_App: context for Claude sessions

BSIT capstone, Davao Oriental State University – Banaybanay Extension Campus: *Solar-Powered IoT Seismic Intensity Monitoring and Early Warning System*. This repo is the **Flutter mobile app**. It also owns the Realtime Database rules (`database.rules.json`) and the trusted Node scripts in `tools/admin_bootstrap/`.

## Read first
1. **[FIREBASE_CONTRACT.md](FIREBASE_CONTRACT.md)**: the Firebase paths, exact fields, accounts and rules shared by the three repos. An identical copy is in each repo; when you change it, copy it to the other two.
2. **[mobileapp.md](mobileapp.md)**: full description of this codebase. If it and the code disagree, the code wins.

## The three repos (same parent folder `C:\Users\ciman\Documents\CAPSTONE\Earthquake\`)
| Repo | What | Context file |
|---|---|---|
| `SIM/` | The seismic node: Orange Pi One + ADXL355, Python services, offline Wi-Fi dashboard, **Firebase uplink**. Not a git repo. | `SIM/CLAUDE.md`, progress in `SIM/workflow/PROGRESS.md` |
| `Seismic-web/` | Next.js web dashboard | `Seismic-web/CLAUDE.md` + `webapp.md` |
| `Seismic_App/` | This repo | this file + `mobileapp.md` |

## Status
- **2026-12-24 (uncommitted): matches the node's dashboard and the web app.** PEIS from `pga`, detected events from `/events`, full-screen alarm with sound at PEIS IV, "Right now" card, Help & terms in 3 languages, Bantay, pastel theme, "System is offline" screen. Demo mode and all mock data removed: never add them back. Details in `mobileapp.md` section 4.
- `assets/i18n/texts.json` and `assets/bantay/` are generated: `node tools/gen_texts/gen.cjs`.
- Build: `flutter build apk --release --dart-define-from-file=firebase.env.json` (without the env file the app only shows "not set up").

- **2026-12-26 (uncommitted): offline screen names the broken part** (internet / server / sensor), with Try again and See past records, as on the web app. Details in `mobileapp.md` section 4. The `offline.*` texts come from `Seismic-web/src/i18n/webTexts.ts` through the generator.

### Earlier (2026-12-14)
- The data source is changing from the old ESP32 + MPU6050 to the Orange Pi node. It writes **the same** `/readings` records (6 fields, magnitude with gravity in m/s², thresholds 10.5 / 12), one every 2 s, keyed by epoch ms.
- Added 2026-12-14, **uncommitted** (the user reviews before committing):
  - `tools/admin_bootstrap/bootstrap-sensor.cjs` (`npm run bootstrap:sensor`): creates the node's account `sensor-banaybanay-01@seismic.app` with the claim `sensor: true`. It refuses admin accounts and prints a generated password once.
  - `tools/admin_bootstrap/prune-readings.cjs` (`npm run prune:readings`, `--dry-run`, `KEEP_DAYS` default 14): deletes old `/readings` from the PC, since the sensor account may not delete.
  - `database.rules.json`: a new `/sensors/$sensorId` rule (sensor claim, exactly `name, lastSeen, online, batteryVoltage, solarVoltage, firmware`).
  - `.gitignore`: service-account key patterns.
- **2026-12-16, published 2026-12-18:** `database.rules.json` now also accepts an optional `pga` (number ≥ 0) in `/readings` and a new `/events/$eventId` path (sensor claim, exactly `start, end, timestamp, pga, magnitude, status, x, y, z`). 18/18 emulator checks.
- **`database.rules.json` is the live rule set** (published 2026-12-14 with firebase-admin `setRules`; 46/46 emulator checks). It accepts both apps' announcement formats and requires the `admin` claim for all admin writes (the web admin uses Firebase Auth since 2026-12-14). Test changes on the emulator before publishing; see the contract.
- Next steps for going live are in `SIM/workflow/PROGRESS.md`, Next steps #3.

## Rules for working in this repo
- **Don't change the reading schema or the thresholds here alone.** It's a coordinated change: rules + `SeismicData.fromRealtimeDatabase` + web types + node uplink.
- Never give the `admin` or `sensor` claim from the app. Service-account keys stay outside the repo (`GOOGLE_APPLICATION_CREDENTIALS`).
- The `linux/`, `macos/`, `windows/` generated plugin files were already modified before 2026-12-14 (Flutter tooling). Leave them alone unless asked.
- **Don't commit or push** unless the user asks.
- **Live Seismograph** (2026-12-26): the node's waveform from `/wave`; `lib/models/wave.dart` is the twin of the web's `src/lib/wave.ts`, `trace_chart.dart` of the node's `TraceChart.js`: keep them in step.
- **Notification icon:** `drawable/ic_stat_quake`, kept by `res/raw/keep.xml`. Images named only in Dart are removed from release builds.
- **Admin pages (2026-12-27):** copy the node's own admin page (`SIM/web/ui`), never the other way. Data from `/nodeAdmin`, `/nodeLabel`, `/locations` (`models/node_report.dart`, `services/node_admin_service.dart`). `services/location_changes.dart` is the twin of the web's `src/lib/locations.ts`. `test/node_report_fixture.json` is a real report used only by tests.
- **Announcements:** one format shared with the web app since 2026-12-26 (`lib/services/announcement_changes.dart`, twin of the web's `src/lib/announcements.ts`). See the contract. Admin login: username `SIM` = `admin@seismic.app` (`admin_auth_service.dart`), never a password in the code.
- **Later, planned:** battery/solar and push alarms through new contract fields.

**Expected Shaking: Next 7 Days (2026-12-28, copies the node's dashboard):** `NextDaysCard` at the bottom of the Analytics tab and on the admin page `admin_estimator_screen.dart`; it replaced the Seismic Activity Outlook and the estimator form. The numbers are in `assets/model/shaking.json`, GENERATED by `SIM/tools/export_model.py`; the rules are in `lib/core/utils/shaking.dart` (keep in step with the node's `utils/shaking.js`). The range is the same for all 7 days on purpose (dates do not help: tested). Always a 3-level range and "Not a prediction"; never a daily chance or "danger"; never connected to the alarm.

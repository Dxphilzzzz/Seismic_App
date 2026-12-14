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

## Status (2026-12-14)
- The data source is changing from the old ESP32 + MPU6050 to the Orange Pi node. It writes **the same** `/readings` records (6 fields, magnitude with gravity in m/s², thresholds 10.5 / 12), one every 2 s, keyed by epoch ms. **No app code change is needed**: `FirebaseSensorService` already reads `readings`.
- Added 2026-12-14, **uncommitted** (the user reviews before committing):
  - `tools/admin_bootstrap/bootstrap-sensor.cjs` (`npm run bootstrap:sensor`): creates the node's account `sensor-banaybanay-01@seismic.app` with the claim `sensor: true`. It refuses admin accounts and prints a generated password once.
  - `tools/admin_bootstrap/prune-readings.cjs` (`npm run prune:readings`, `--dry-run`, `KEEP_DAYS` default 14): deletes old `/readings` from the PC, since the sensor account may not delete.
  - `database.rules.json`: a new `/sensors/$sensorId` rule (sensor claim, exactly `name, lastSeen, online, batteryVoltage, solarVoltage, firmware`).
  - `.gitignore`: service-account key patterns.
- **`database.rules.json` is the live rule set** (published 2026-12-14 with firebase-admin `setRules`; 46/46 emulator checks). It accepts both apps' announcement formats and requires the `admin` claim for all admin writes (the web admin uses Firebase Auth since 2026-12-14). Test changes on the emulator before publishing; see the contract.
- Next steps for going live are in `SIM/workflow/PROGRESS.md`, Next steps #3.

## Rules for working in this repo
- **Don't change the reading schema or the thresholds here alone.** It's a coordinated change: rules + `SeismicData.fromRealtimeDatabase` + web types + node uplink.
- Never give the `admin` or `sensor` claim from the app. Service-account keys stay outside the repo (`GOOGLE_APPLICATION_CREDENTIALS`).
- The `linux/`, `macos/`, `windows/` generated plugin files were already modified before 2026-12-14 (Flutter tooling). Leave them alone unless asked.
- **Don't commit or push** unless the user asks.
- **Known issue (not fixed):** the mobile and web apps write `/announcements` in different formats. See the contract.
- **Later, planned:** node-only data (PGA, detected events, battery/solar) through new contract fields.

# test.md: Code Guide for Debugging, Adding, Editing and Removing Features

**Project:** Solar-Powered IoT Seismic Intensity Monitoring and Early Warning System (BSIT capstone, Davao Oriental State University – Banaybanay Extension Campus).
**Checked against the code:** 2026-12-28. If this file and the code disagree, the code is right.
**The same file is in all three projects:** `SIM/`, `Seismic-web/` and `Seismic_App/`. When you change one copy, copy it to the other two.
**Paths:** the three folders sit next to each other. A path without a project name belongs to `SIM/`, except in section 4 (website) and section 5 (app).

## 0. How to use this file

**For a person:** give this file to any AI together with your request. If the AI cannot open the project folder, also paste the files named in [section 9](#9-find-the-right-file) for that feature.

Prompt to copy:

```
Read test.md first. It describes my capstone project.
Task: <debug / add / edit / remove> <describe it in one or two sentences>
Where I see it: <node dashboard / website / mobile app / Pi terminal>
Error or wrong behaviour: <paste the exact message, or "none">
Tell me which files change, make the smallest change that works,
and tell me how to test it and how to undo it.
```

**For the AI, before changing anything:**

1. Find the part in section 9, then read the whole file it names. Do not guess function names.
2. Check section 7 (values that exist in several places) and section 8 (rules).
3. Make the smallest change. Do not rewrite or reformat files that already work.
4. Test (section 12). Say honestly what was not tested.
5. Ask the user before deploying, committing, pushing, changing Firebase rules or deleting data.

More detail: `SIM/CLAUDE.md` (full reference and history), `Seismic-web/webapp.md` (website), `Seismic_App/mobileapp.md` (app), `FIREBASE_CONTRACT.md` (cloud data), `workflow/PROGRESS.md` (status), `workflow/MAGNITUDE_RRL.md` (formulas and sources).

---

## 1. The system in one minute

An **Orange Pi One** reads an **ADXL355** accelerometer 500 times a second. It computes how strong the shaking is, saves it on the SD card, and shows it in two ways:

- **Offline:** its own dashboard, over the Wi-Fi of an access point (`http://10.0.0.1`). No internet needed.
- **Online:** it sends results to **Firebase**. The website and the mobile app read them there.

An alarm appears on any open dashboard when the shaking reaches **PEIS IV** or higher.

The system **detects and reports shaking that is happening**. It does not predict earthquakes.

| Folder (all inside `Earthquake\`) | What it is | Language | Git |
|---|---|---|---|
| `SIM\` | The node: sensor, database, local dashboard, Firebase sender | Python 3, plain HTML/CSS/JS | **No git: make a backup copy before editing** |
| `Seismic-web\` | Public and admin website | Next.js, React, TypeScript, Tailwind | GitHub; work on `firebase-go-live`, branch `main` = live site |
| `Seismic_App\` | Android app; also owns the Firebase rules | Flutter (Dart) | GitHub, branch `firebase-go-live` |

---

## 2. Data flow

```
 ADXL355 sensor (X, Y, Z, 500 samples/s)
      │ SPI, read every 20 ms
      ▼
 seismic-acq  (acquisition/)
   calibrate → time-stamp → filter 0.1–25 Hz → PGA, status → detect events
      │                │                    │
      │ 1 row/second   │ confirmed event    │ live waveform, ~50 samples/s
      ▼                ▼                    ▼
 SQLite `readings`   SQLite `events`       RAM /run/seismic/wave.bin
                     + events/<start>.npz        │
      │                │                    │
      ├────────────────┴────────────────────┤
      ▼                                     ▼
 seismic-web (web/app.py)             seismic-uplink (uplink/)
   REST API + HTML pages                needs internet + correct clock
      │                                     │
      ▼                                     ▼
 Phone on the node's Wi-Fi            Firebase Realtime Database
 http://10.0.0.1 (offline)              │                │
                                        ▼                ▼
                                    Website          Mobile app
```

Two more services help: `seismic-net` (access point, captive portal, firewall) and `seismic-gps` (GPS reader; no module is connected yet).

### One reading, step by step

| # | What happens | Where |
|---|---|---|
| 1 | Read the sensor's FIFO buffer, get X/Y/Z in g | `ADXL355.read_fifo()` in `acquisition/adxl355.py` |
| 2 | Apply the six-position calibration | `Calibration.apply()` in `common/calibration.py` |
| 3 | Give each sample a time, convert to m/s² | `Processor.add()` in `acquisition/processor.py`, `SampleClock` in `acquisition/timing.py` |
| 4 | Band-pass filter 0.1–25 Hz (this also removes gravity) | `BandPass` in `acquisition/detector.py` |
| 5 | Each second: peak total acceleration, PGA, status | `Processor._close()` |
| 6 | Look for an earthquake-like event (STA/LTA) | `StaLta.update()` and `StaLta._judge()` in `acquisition/detector.py` |
| 7 | Save the row | `db.insert_readings()` in `storage/db.py` |
| 8a | Local page asks every second | `GET /api/latest` in `web/app.py` → `ApiSeismicService.js` |
| 8b | Every 2 s the strongest row goes to Firebase | `Uplink.step()` in `uplink/main.py`, `reading_record()` in `uplink/firebase.py` |
| 9 | PGA becomes PEIS **in the browser or app**, not on the Pi | `intensity.js`, `intensity.ts`, `intensity.dart` |
| 10 | Alarm if the level is sustained | `QuakeAlertView.js`, `QuakeAlert.tsx`, `alarm_controller.dart` |

### What the numbers mean

| Name | Unit | Meaning |
|---|---|---|
| `magnitude` | m/s² | **Total acceleration including gravity** (about 9.8 at rest). It is NOT the Richter magnitude. |
| `status` | text | From `magnitude`: below 10.5 = WEAK, 10.5 to below 12 = MODERATE, 12 or more = STRONG. An older rule, kept for the apps. |
| `pga_gal` (Firebase: `pga`) | gal = cm/s² | Peak ground acceleration, gravity removed. **The main value.** |
| PEIS | I to X | Intensity estimated from PGA (Worden et al. 2012, then PEIS ≈ MMI). |
| `ts` / `timestamp` | epoch ms | End of the one-second window. |

PEIS starts at (gal): II 0.8 · III 2.9 · **IV 12.9 (alarm)** · V 44.5 · VI 83 · VII 155 · VIII 288 · IX 1000.

---

## 3. Node code (`SIM/`)

### Services on the Pi

| Service | Command | Job | Status file |
|---|---|---|---|
| `seismic-acq` | `python3 -m acquisition.main` | Sensor → database | `/run/seismic/acq.json` |
| `seismic-web` | `python3 -m web.app` | Dashboard and API, port 80 | none |
| `seismic-uplink` | `python3 -m uplink.main` | Database → Firebase | `/run/seismic/uplink.json` |
| `seismic-net` | `python3 -m network.manager` | Access point, DHCP, DNS, firewall (runs as root) | `/run/seismic-net/state.json` |
| `seismic-gps` | `python3 -m gps.main` | GPS → status | `/run/seismic/gps.json` |

The services do not call each other. They share the SQLite database and small files in `/run` (RAM). One can fail while the others continue.

### Files

| File | Use |
|---|---|
| `config.yaml` | All settings: node name, thresholds, detection, Firebase switches, network |
| `common/config.py` | Loads `config.yaml` and holds the default values (`DEFAULTS`) |
| `common/intensity.py` | `classify()`: WEAK / MODERATE / STRONG |
| `common/calibration.py` | Calibration math; load, save, apply |
| `common/clock.py` | Is the clock synced by NTP? |
| `common/wavering.py` | The live waveform buffer in RAM (last 10 minutes) |
| `acquisition/main.py` | Main loop, saves events, nightly clean-up. **Time-critical.** |
| `acquisition/adxl355.py` | Sensor driver (registers, FIFO, ID check) |
| `acquisition/processor.py` | One-second results: total acceleration, PGA, status |
| `acquisition/detector.py` | Filter and STA/LTA event detection |
| `acquisition/recorder.py` | Cuts out the 500 Hz waveform of an event |
| `acquisition/timing.py` | Real sample rate and the time of each sample |
| `storage/db.py` | **All** SQL: tables, inserts, queries, summaries, clean-up |
| `web/app.py` | All API routes, captive portal, static files |
| `web/auth.py` | Local admin login, password hash, login limit |
| `web/node_status.py` | Builds `/api/status` |
| `web/specs.py` | The 11 expert requirements (admin page) |
| `web/ui/` | **Dashboard source: edit here** |
| `web/build_ui.py` | Turns `web/ui/` into `web/static/` |
| `web/static/` | **Generated. Never edit.** |
| `uplink/main.py` | What to send and when, retry, heartbeat |
| `uplink/firebase.py` | Sign-in, HTTP, exact record fields |
| `uplink/wave.py` | Live waveform → `/wave` |
| `uplink/report.py` | Admin data → `/nodeAdmin`, `/nodeLabel` |
| `network/manager.py`, `network/render.py` | Detect the access point; write the DHCP/DNS and firewall settings |
| `gps/main.py`, `gps/nmea.py` | Serial port; GPS sentence parser |
| `tools/` | `calibrate.py`, `noise_test.py`, `timing_test.py`, `export_model.py` |
| `deploy/` | `push.ps1` (PC → Pi), `setup_pi.sh` (first setup), `*.service` files |
| `tests/` | Automatic tests. `fake_gps.py` is only for tests. |

### Dashboard source (`web/ui/`)

Pages: `index.html` (public), `admin.html` (admin), `login.html`. Plain JavaScript, no framework, everything under `window.Seismic`.

```
Service (gets data) → Model (keeps data, rules) → Controller → View (writes to the HTML)
```

| Folder in `assets/js/` | Use |
|---|---|
| `config.js` | Limits, polling times, 10.5 / 12 thresholds |
| `services/` | API calls: `ApiSeismicService`, `WaveService`, `NodeStatusService`, `SpecsService` |
| `models/` | State and rules: `SeismicModel` (readings, events, analytics, `sustained()`), and others |
| `views/` | One file per part of the page: `KpiView`, `SeismographView`, `QuakeAlertView`, … |
| `charts/` | `TraceChart` (seismograph), `LineChart`, `BarChart` |
| `utils/` | `intensity.js` (PEIS), `i18n.js` (3 languages), `glossary.js` (Help texts), `shaking.js` (Next 7 Days) |
| `controllers/DashboardController.js` | **Connects everything**, for both the public and admin page |

CSS: `assets/css/main.css` imports one file per component. Colours are in `base/tokens.css`.

---

## 4. Website code (`Seismic-web/`)

| File in `src/` | Use |
|---|---|
| `app/page.tsx`, `app/admin/page.tsx`, `app/admin/login/page.tsx` | The three pages |
| `components/dashboard/Dashboard.tsx` | **Main layout**, public and admin (`role`) |
| `components/dashboard/*.tsx` | One file per panel: `KPICards`, `EventTable`, `AnalyticsPanel`, `QuakeAlert`, `SpecsPanel`, `EstimatorPanel`, … |
| `components/charts/*.tsx` | `Seismograph`, `XYZChart`, `MagnitudeHistory` |
| `hooks/useSeismicData.ts` | Reads `/readings` (newest 500) |
| `hooks/useEvents.ts`, `useWave.ts`, `useSensors.ts`, `useLocations.ts`, `useNodeReport.ts`, `useAnnouncements.ts` | Read the other Firebase paths |
| `hooks/useLiveStatus.ts` | LIVE or OFFLINE, and which part is broken |
| `hooks/useAuth.ts` | Admin login (Firebase Auth, `admin` claim) |
| `lib/firebase.ts` | Firebase connection (settings in `.env.local`) |
| `utils/intensity.ts` | PEIS and the alarm rule |
| `utils/index.ts` | Thresholds, formatting, analytics, CSV/Excel export |
| `i18n/webTexts.ts` | Texts used only by the website |
| `i18n/glossaryData.ts`, `i18nData.ts`, `data/shaking.json` | **Generated. Never edit.** |

---

## 5. Mobile app code (`Seismic_App/`)

| File in `lib/` | Use |
|---|---|
| `main.dart` | Start-up |
| `core/providers/seismic_provider.dart` | Live data, events, LIVE/OFFLINE |
| `core/providers/wave_provider.dart` | Live waveform |
| `core/utils/intensity.dart` | PEIS and the sustained rule |
| `core/theme/` | Colours and theme |
| `services/firebase_sensor_service.dart` | Reads Firebase |
| `services/` (others) | Admin login, announcements, notifications, alarm sound |
| `models/` | Data classes (`SeismicData` = one reading) |
| `features/dashboard/`, `analytics/`, `history/`, `system/` | The four tabs |
| `features/alarm/` | `alarm_controller.dart` (rules), `alarm_overlay.dart` (screen) |
| `features/admin/screens/` | Admin pages |
| `shared/widgets/bottom_nav_bar.dart` | The list of tabs |

Outside `lib/`: `database.rules.json` (Firebase rules), `tools/admin_bootstrap/` (create accounts, delete old readings), `tools/gen_texts/gen.cjs` (makes `assets/i18n/texts.json`, which is **generated**).

---

## 6. Where the data is stored

### 6.1 SQLite on the Pi: `/var/lib/seismic/seismic.db`

The tables are defined in `SCHEMA` at the top of `storage/db.py`.

| Table | Columns | Kept |
|---|---|---|
| `readings` | `ts` (key), `magnitude`, `x`, `y`, `z`, `status`, `pga_gal`, `uploaded`, `clock_ok` | 30 days, and always around events |
| `events` | `start` (key), `end`, `peak_ts`, `magnitude`, `x`, `y`, `z`, `status`, `pga_gal`, `sta_lta`, `waveform`, `clock_ok`, `uploaded` | Forever |
| `hourly` | `hour` (key), `seconds`, `mag_avg`, `mag_max`, `mag_min`, `pga_max`, `pga_median` | Forever |
| `announcements`, `activities` | Local notices and the admin log | Log: newest 200 |
| `locations`, `settings` | Node location chosen by the admin | Until changed |

`uploaded` in `readings`: 0 = waiting, 1 = handled, 2 = skipped (clock not verified, or too old).

Also in `/var/lib/seismic/`: `events/*.npz` (500 Hz waveforms), `calibration.json`, `admin.db`, `secret_key`, `firebase-sensor.json`. The last three are **secret**.

### 6.2 API of the node (`web/app.py`)

| Endpoint | Returns |
|---|---|
| `GET /api/latest?since=<ms>` | Newest reading, and the readings after `since` |
| `GET /api/history?limit=&from=&to=` | Older readings |
| `GET /api/events` | Detected events |
| `GET /api/events/<id>/waveform` | 500 Hz record as CSV (`?format=npz` for the original) |
| `GET /api/summary?period=day\|month\|year` | Period comparison |
| `GET /api/wave` | Live waveform |
| `GET /api/status`, `/api/info`, `/api/thresholds`, `/api/announcements` | Health, node name and GPS, 10.5 / 12, notices |
| `POST /api/login`, `POST /api/logout`, `GET /api/session` | Admin session |
| `/api/admin/specs`, `/api/admin/announcements`, `/api/admin/locations`, `/api/admin/settings` | Admin only |

Every POST/PUT/DELETE needs the header `X-Requested-With: seismic`. In the UI, `S.utils.Api` adds it.

### 6.3 Firebase Realtime Database

| Path | Written by | Read by |
|---|---|---|
| `/readings/{ts}`: `magnitude, status, x, y, z, timestamp`, optional `pga` | Node, every 2 s | Website, app |
| `/events/{start}`: 9 fields | Node | Website, app |
| `/wave/{s000–s299}` | Node, last 10 minutes | Website, app |
| `/sensors/{id}` | Node, every 30 s | Website admin |
| `/nodeAdmin/{id}` | Node | Admins only |
| `/nodeLabel/{id}` | Node | Website, app |
| `/locations`, `/announcements` | Website and app admins | Website, app |
| `/activityLogs`, `/announcementLogs` | Website and app admins | Website (activity), app admin |

The rules **refuse any field that is not on the list**. Full details: `FIREBASE_CONTRACT.md`.

---

## 7. Values that exist in more than one place

Change **every copy together**, or the three screens will disagree.

| Value | Copies |
|---|---|
| Alarm level (PEIS IV) | `SIM/web/ui/assets/js/utils/intensity.js` (`ALERT_LEVEL`) · `Seismic-web/src/utils/intensity.ts` (`ALERT_LEVEL`) · `Seismic_App/lib/core/utils/intensity.dart` (`alertLevel`) · also the texts in `glossary.js`, `i18n.js` and `index.html`/`admin.html` |
| PGA → PEIS formula | The same three files (`mmiFromPga`, `peis`) |
| Sustained rule against knocks | Node: 2 of the last 3 seconds (`SUSTAIN`, `SeismicModel.sustained()`). Website and app: the 2 newest readings (`sustained()`) |
| 10.5 / 12 thresholds | `SIM/config.yaml` · `SIM/web/ui/assets/js/config.js` · `Seismic-web/src/utils/index.ts` · `Seismic_App/lib/models/seismic_data.dart` |
| Fields of a reading | `reading_record()` in `SIM/uplink/firebase.py` · `Seismic_App/database.rules.json` · `Seismic_App/lib/models/seismic_data.dart` · `Seismic-web/src/types/index.ts` and `useSeismicData.ts` |
| Seismograph drawing | `TraceChart.js` · `Seismograph.tsx` · `trace_chart.dart` |
| Next 7 Days rules | `shaking.js` · `shaking.ts` · `shaking.dart` (numbers come from `tools/export_model.py`) |
| `FIREBASE_CONTRACT.md` | One identical copy in each of the three folders |

Values in one place only (`SIM/config.yaml`, then restart the service): event detection (`detection:`), days kept (`storage.keep_days`), default node name (`node:`), GPS port (`gps:`), access point (`network:`), Firebase switches (`firebase:`).

---

## 8. Rules: do not break these

1. **Never edit generated files:** `web/static/`, `shakingData.js`, `shaking.json`, `glossaryData.ts`, `i18nData.ts`, `texts.json`. Edit the source and generate again.
2. **Never add fake, sample or simulated data** to a screen or to the Pi. If there is no data, show "-" or "waiting".
3. **Nothing slow in the loop of `acquisition/main.py`.** The sensor buffer is full after about 64 ms, and then samples are lost. Slow work goes to the background thread (`_worker`).
4. **Keep database writes short** in all services, for the same reason.
5. **New Firebase field or path, in this order:** rules → website and app → node. In the wrong order Firebase refuses the readings and the uplink shows `auth_error`.
6. **No internet files in the node dashboard** (no CDN, no Google Fonts). It must work offline.
7. **Keep the Pi light:** use apt packages. No FastAPI/pydantic, no Firebase SDK, no npm on the Pi.
8. **The alarm sound is always on.** Do not add a mute button.
9. **"Expected Shaking: Next 7 Days" is not a prediction.** All 7 days show the same range on purpose. Never connect it to the alarm.
10. **Never put passwords, `firebase-sensor.json`, `secret_key` or service-account keys** in code, in this file or in an AI chat.
11. Text on the public pages has 3 languages (English, Bisaya, Filipino). Change all three.

---

## 9. Find the right file

Short names: views, services, models and utils are in `SIM/web/ui/assets/js/`; `.tsx` files are in `Seismic-web/src/components/`; `.dart` files are in `Seismic_App/lib/`.

| Part on the screen | Node | Website | App |
|---|---|---|---|
| Top cards (KPI) | `KpiView.js` + `data-kpi` in the HTML | `KPICards.tsx` | `kpi_grid.dart` |
| "Right now" card | `StatusHeroView.js` | `StatusHero.tsx` | `status_hero.dart` |
| Live Seismograph | `SeismographView.js`, `TraceChart.js`, `WaveService.js` | `Seismograph.tsx`, `useWave.ts` | `seismograph_panel.dart`, `trace_chart.dart` |
| Full-screen alarm | `QuakeAlertView.js`, `quake-alert.css` | `QuakeAlert.tsx` | `alarm_controller.dart`, `alarm_overlay.dart` |
| Event log | `EventTableView.js` | `EventTable.tsx` | `history_screen.dart` |
| Analytics | `AnalyticsView.js`, `SeismicModel.analytics()` | `AnalyticsPanel.tsx`, `computeAnalytics()` | `analytics_screen.dart`, `analytics.dart` |
| Activity chart | `TrendChartView.js` | `Dashboard.tsx` (`trendData`) | none |
| X/Y/Z chart | `AxesChartView.js` | `XYZChart.tsx` | `analytics_screen.dart` |
| Intensity history | `MagnitudeHistoryView.js` | `MagnitudeHistory.tsx` | `time_pattern_panel.dart` ("Shaking History") |
| Period comparison | `SummaryView.js`, `db.summary()` | `PeriodPanel.tsx` (admin) | `admin_periods_screen.dart` |
| Next 7 Days | `EstimatorView.js`, `shaking.js` | `EstimatorPanel.tsx` | `next_days_card.dart` |
| Help & terms, languages | `glossary.js`, `i18n.js`, `GlossaryView.js` | `HelpDialog.tsx`, `webTexts.ts` | `help_sheet.dart`, `app_texts.dart` |
| Announcements | `AnnouncementModel.js`, `AdminModalView.js`, `storage/db.py` | `AdminAnnouncements.tsx`, `lib/announcements.ts` | `announcement_service.dart`, `announcement_changes.dart` |
| Location label | `LocationView.js` | `LocationPanel.tsx`, `useLocations.ts` | `admin_location_screen.dart` |
| 11 requirements | `web/specs.py`, `SpecsView.js` | `SpecsPanel.tsx` | `admin_specs_screen.dart` |
| Node health (admin) | `web/node_status.py`, `NodeStatusView.js` | `NodeStatusPanel.tsx` | `node_status_panel.dart` |
| Login | `web/auth.py`, `LoginView.js` | `useAuth.ts` | `admin_auth_service.dart` |
| LIVE / OFFLINE | `ApiSeismicService.js` | `useLiveStatus.ts`, `OfflineScreen.tsx` | `seismic_provider.dart`, `offline_screen.dart` |
| Colours | `tokens.css` | `tailwind.config.ts`, `globals.css` | `app_colors.dart` |

---

## 10. How to add, edit or remove a feature

**First, always:** copy the `SIM` folder (it has no git), or in the other two run `git status` and create a branch.

### 10.1 Change a text, a colour or a setting

- **Text on the node page:** `web/ui/index.html` **and** `web/ui/admin.html` (both have their own copy of shared panels). Translated texts: `utils/i18n.js`. Help texts: `utils/glossary.js`. Then deploy.
- **Colour:** `web/ui/assets/css/base/tokens.css`.
- **Setting:** `config.yaml`, then deploy.
- **Same words on the website and app:** after changing `i18n.js` or `glossary.js`, run `node tools/gen_texts.cjs` in `Seismic-web` and `node tools/gen_texts/gen.cjs` in `Seismic_App`.

### 10.2 Add a KPI card (example: average PGA)

**Node dashboard**

1. In `web/ui/index.html`, inside `<section class="kpi-grid" id="kpis">` (and in `admin.html` if the admin also needs it):

```html
<article class="kpi card card--alt tone-blue" data-kpi="average">
  <div class="kpi__head"><span class="icon-tile icon-tile--sm"><span class="icon icon--sm" data-icon="activity"></span></span></div>
  <p class="kpi__label">Average PGA</p>
  <p class="kpi__value" data-bind="value">-</p>
  <p class="kpi__sub">gal · last few minutes</p>
</article>
```

2. In `web/ui/assets/js/views/KpiView.js`, change the first line of `render` and add the card before the end of the method:

```js
render({ live, events, isConnected, history }) {
  // ... the existing cards stay here ...
  const pgas = history.map((r) => r.pga).filter((v) => v != null);
  const average = pgas.length ? pgas.reduce((sum, v) => sum + v, 0) / pgas.length : null;
  this.#card("average", { value: average == null ? "-" : average.toFixed(2) });
}
```

3. Deploy and reload the page.

**Website** (`Seismic-web/src/components/dashboard/KPICards.tsx`)

1. Before `const allCards = [`:

```tsx
const pgas = history.map((r) => r.pga).filter((v): v is number => v != null);
const average = pgas.length ? pgas.reduce((sum, v) => sum + v, 0) / pgas.length : null;
```

2. As a new item in `allCards`:

```tsx
{
  id: "average",
  label: "Average PGA",
  value: average == null ? "-" : average.toFixed(2),
  icon: Activity,
  color: "#3B82F6",
  sub: "gal · recent readings",
  info: ["analytics", "average PGA"],
},
```

3. For the public page, add `"average"` to the list `["intensity", "pga", "peak", "health"]` below it.

**Mobile app** (`Seismic_App/lib/features/dashboard/widgets/kpi_grid.dart`)

1. Before `return StatGrid(`:

```dart
final pgas = provider.historicalData.map((r) => r.pga).whereType<double>();
final average = pgas.isEmpty
    ? null
    : pgas.reduce((a, b) => a + b) / pgas.length;
```

2. As a new item in `stats:`:

```dart
Stat(
  'Average PGA',
  average?.toStringAsFixed(2) ?? '-',
  'gal · recent readings',
  Icons.show_chart_rounded,
  AppColors.primaryBlue,
  info: 'analytics',
),
```

### 10.3 Add a new panel

**Node dashboard**

1. Add `<section class="card" id="my-panel">` to the HTML, with `data-bind="name"` on the elements that show values.
2. Create `assets/js/views/MyPanelView.js`. Copy a small view such as `OverviewView.js` and rename it.
3. Add its `<script defer src="...">` line to the HTML, **before** `DashboardController.js`.
4. In `DashboardController.js`: create it in `this.views` and call its `render(...)` in `#renderSeismic()`.
5. New CSS file: add an `@import` in `main.css`, above `utilities.css`.

If the panel is only on one page, create the view only for that page (`if (this.isAdmin)`). A view whose HTML is missing stops the whole page (see 10.4).

**Website:** create `src/components/dashboard/MyPanel.tsx`:

```tsx
"use client";

import { Activity } from "lucide-react";
import { Panel, muted } from "@/components/dashboard/Panel";
import type { SeismicEvent } from "@/types";

export function MyPanel({ events, isDarkMode }: { events: SeismicEvent[]; isDarkMode: boolean }) {
  return (
    <Panel icon={Activity} color="#3B82F6" title="My panel" info="events" subtitle="Short explanation" isDarkMode={isDarkMode}>
      <p className={muted(isDarkMode)}>{events.length} events detected</p>
    </Panel>
  );
}
```

Then import it in `Dashboard.tsx` and place `<MyPanel events={events} isDarkMode={isDarkMode} />` where you want it. For admins only: `{role === "admin" && <MyPanel ... />}`.

**Mobile app:** create `lib/features/dashboard/widgets/my_panel.dart`:

```dart
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../shared/widgets/custom_card.dart';

class MyPanel extends StatelessWidget {
  const MyPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final events = context.watch<SeismicProvider>().events;
    return CustomCard(child: Text('${events.length} events detected'));
  }
}
```

Then import it in `dashboard_screen.dart` and add `const MyPanel(), gap,` to the `children` list.

### 10.4 Remove a feature

- **KPI card (node):** delete its `<article data-kpi="...">`. Nothing else is needed; `KpiView` skips missing cards.
- **Panel (node):** delete the HTML section **and** its lines in `DashboardController.js` (the `new V....View` line and its `render` calls), in both pages. If only the HTML is removed, the page stops with `root element "#..." not found`, because one controller serves both pages. To hide it safely, add the `hidden` attribute to the section instead.
- **Panel (website):** delete the component line in `Dashboard.tsx` and its unused import.
- **Card (website):** delete its object in `allCards` and its `id` in the public list.
- **Card or panel (app):** delete its `Stat(...)`, or its widget and the `gap` after it in the screen file, and the unused import.
- **Tab (app):** delete the same position from both lists in `bottom_nav_bar.dart` (`_screens` and `items`).
- **Service (Pi):** `sudo systemctl disable --now seismic-gps` turns one off without deleting code.
- **Firebase sending:** set `send_wave`, `send_admin` or `send_pga_events` to `false` in `config.yaml`. Without `send_pga_events` the website and app have no PEIS, and **their alarm cannot sound**.

### 10.5 Add an API endpoint

In `web/app.py`, inside `create_app()`, next to the other routes:

```python
@app.get("/api/count")
def api_count():
    total = conn().execute("SELECT COUNT(*) FROM events").fetchone()[0]
    return jsonify(now=_now_ms(), events=total)
```

For admins only, make `require_admin()` the first line. Longer SQL goes into a function in `storage/db.py`. Add a test in `tests/test_web.py`.

### 10.6 Add a database column

1. Add it to the table in `SCHEMA` in `storage/db.py` (new installations).
2. Add it to the list in `_migrate()` (the existing database on the Pi).
3. For `readings`, also update `COLUMNS`, `insert_readings()` (including the number of `?`) and `to_api()`. Fill the value in `Processor._close()`.
4. Add a test in `tests/test_db.py`.

### 10.7 Add a Firebase field

1. `Seismic_App/database.rules.json`: allow the new field. Test on the emulator, then publish.
2. Website: `src/types/index.ts` and `normalizeReading()` in `useSeismicData.ts`. App: `lib/models/seismic_data.dart`.
3. Node: `reading_record()` in `uplink/firebase.py`, then deploy.
4. Update `FIREBASE_CONTRACT.md` in all three folders.

### 10.8 Make event detection more or less sensitive

`detection:` in `config.yaml`:

| Setting | Now | Effect |
|---|---|---|
| `trigger_ratio` | 4.0 | Lower = more sensitive, more false triggers |
| `min_duration_s` | 3.0 | Lower = shorter shaking counts, but knocks may pass |
| `min_pga_gal` | 0.5 | Lowest strength of an event |

This changes the **event log** only. The **alarm** is separate and uses PEIS (section 7).

---

## 11. Debugging

### Commands (from the PC; `opi` is the SSH shortcut to the Pi)

```bash
ssh opi 'systemctl is-active seismic-acq seismic-web seismic-net seismic-gps seismic-uplink'
ssh opi 'journalctl -u seismic-acq -n 50 --no-pager'      # last log lines; change the name for another service
ssh opi 'cat /run/seismic/acq.json'                       # sensor state
ssh opi 'cat /run/seismic/uplink.json'                    # Firebase state
ssh opi 'sudo systemctl restart seismic-web'
ssh opi 'sqlite3 -readonly /var/lib/seismic/seismic.db "SELECT ts, magnitude, pga_gal, status FROM readings ORDER BY ts DESC LIMIT 5"'
```

In a browser: press F12, then look at **Console** (errors) and **Network** (failed requests).

Find the broken step first: sensor (`acq.json`) → database (`sqlite3`) → API (`/api/latest`) → page (F12). For the website and app: `uplink.json` → Firebase console → page.

### Problem → cause → where

| Problem | Likely cause | Check |
|---|---|---|
| Every screen OFFLINE | Sensor wiring, or `seismic-acq` stopped | `sensor_ok` and `error` in `acq.json`; the wiring table in `SIM/CLAUDE.md` (3.3 V only) |
| Node page works, website and app OFFLINE | No internet, clock not synced, or Firebase refused | `state` in `uplink.json` |
| `state: waiting_clock` | No NTP time yet (the Pi has no clock battery) | `timedatectl`; connect the router |
| `state: auth_error` | Wrong password, missing `sensor` claim, or a field the rules refuse | `last_error`; `python3 -m uplink.main test` in `~/seismic-node` |
| `state: no_credentials` | Account not saved on the Pi | `python3 -m uplink.main set-credentials` |
| The page stays on the loading screen or is blank | JavaScript error, often a removed HTML section | F12 Console; section 10.4 |
| My change does not appear | Edited `web/static/`, or did not deploy | Edit `web/ui/`, run `push.ps1`, reload |
| `ModuleNotFoundError` on the Pi after adding a file | A new top-level folder or `web/*.py` file is not in the copy list | The `tar` list in `deploy/push.ps1` |
| Website and app say "Waiting for PGA" | `send_pga_events` is off, or the node started less than 5 s ago | `config.yaml` |
| PGA is high at rest | Fan or motor nearby, or a loose board | Move the fan, fix the board flat (normal: 0.3–0.6 gal) |
| Shaking was not saved as an event | Shorter than 3 s, or in the first 30 s after start | `last_rejected` in `acq.json` gives the reason |
| Website shows no data on your PC, but the live site works | `.env.local` is missing or incomplete | Compare with `.env.local.example`, then restart `npm run dev` |
| Website build or type error | The message names the file and line | `npx tsc --noEmit` in `Seismic-web` |
| Website or app: `permission_denied` | Not signed in as admin, or the Firebase rules refuse the data | `Seismic_App/database.rules.json`; the `admin` claim |
| Website admin panels are empty | `send_admin` is off, or the node is offline | `config.yaml`; `report_error` in `uplink.json` |
| App says "The app is not set up" | Built without the Firebase settings | Build again with `--dart-define-from-file=firebase.env.json` |
| App build or code error | The message names the file and line | `flutter analyze`; after a package change, `flutter pub get` |
| App gives no alarm when fully closed | Known limit: it needs push messages | Keep the app open |
| Alarm has no sound | The browser needs one tap first | Press Start on the opening screen; phone volume |
| Phone does not open the portal | Private DNS, or mobile data is used | Open `http://10.0.0.1` by hand |
| Access point not found | Cable, or detection still running (30 s) | `/run/seismic-net/state.json` |
| `overruns` increases | Something slow in the acquisition loop | `slow loop` in the `seismic-acq` log |
| Admin login fails | Wrong password, or 5 failed tries in 10 minutes | Wait, or `python3 -m web.auth set-password` |
| API answers 403 on POST | Missing header | `X-Requested-With: seismic` |

**Normal, not a bug:** GPS says "no module" (none connected yet) · battery and solar voltage are 0 (no monitor yet) · noise and 24-bit ADC show GAP (limits of the ADXL355, documented) · "trigger rejected: too short" in the log (a knock was correctly ignored).

---

## 12. Test, deploy, undo

### Test

Run each part in its own folder.

```bash
# Node: run on the Pi, after deploying. Two test files at a time, the largest first; about 1 minute (the sensor keeps recording).
ssh opi 'cd ~/seismic-node && ls -S tests/test_*.py | xargs -P 2 -n 1 python3 -m unittest'
# Website (in Seismic-web)
npx tsc --noEmit
# App (in Seismic_App)
flutter analyze
flutter test
```

Each node test file must end with `OK`. The PC has no numpy, Flask or PyYAML, so on the PC only `py -3 -m unittest tests.test_db tests.test_network` works.

### Deploy

| Part | Command | Note |
|---|---|---|
| Node | `powershell -ExecutionPolicy Bypass -File deploy\push.ps1` | In **PowerShell**, not Git Bash, from `SIM`. Builds the page, copies the code, restarts the services. Data is not touched. |
| Node, `.service` or system files | also `ssh -t opi "sudo sh /home/sim/seismic-node/deploy/setup_pi.sh"` | Only when a file in `deploy/` changed |
| Website | `npm run dev` to try it; push to `main` to publish | Needs `.env.local` |
| App | `flutter build apk --release --dart-define-from-file=firebase.env.json` | Without the env file the app says "not set up" |

**Fast change during a demo:** edit `~/seismic-node/config.yaml` on the Pi with `nano` and restart the service. The next deploy overwrites it, so make the same change on the PC.

### Undo

- **Node:** run `deploy\push.ps1` from the backup copy of `SIM`.
- **Website, app:** `git restore <file>` before a commit, `git revert <commit>` after.
- **Database:** code changes do not remove data. Never delete `/var/lib/seismic/`.

### Real shaking test

Shake the board for more than 3 seconds. The alarm sounds, and a real event is saved and also sent to Firebase. Afterwards remove the test event: its row in `events`, its `.npz` file, its `readings` and `hourly` rows, and the `/events` record in the Firebase console. Make a copy of the database first.

---

## 13. Questions the panel may ask

| Question | Short answer |
|---|---|
| Where is the intensity computed? | PGA on the Pi (`processor.py`); PGA → PEIS on the screen (`intensity.js`, `.ts`, `.dart`) |
| How does it ignore a knock? | An event needs 3 consecutive seconds of strong shaking (`_judge()`); the alarm needs 2 of the last 3 seconds |
| What if the internet is lost? | The node keeps recording and its own dashboard keeps working. Up to 24 hours is sent later (`_send_backlog()`) |
| What if the power is lost? | The services start again by themselves (systemd). There is no recording while the power is off |
| Why SQLite and Firebase? | SQLite works offline on the SD card; Firebase shares the data with faraway users |
| Why not send all 500 samples/s? | Too much data. Firebase gets the peak every 2 s and a 50 samples/s waveform; full-rate records of events stay on the Pi |
| Who can write to Firebase? | Readings: only the node's account (`sensor` claim). Announcements and locations: only admins (`admin` claim). See `database.rules.json` |
| Does it predict earthquakes? | No. It reports current shaking. "Next 7 Days" shows what past earthquakes would be felt like in Banaybanay |

## 14. Terms

**ADXL355** the sensor · **SPI** the wire connection to it · **FIFO** the sensor's small buffer · **PGA** strongest ground acceleration · **gal** 1 cm/s² · **PEIS** PHIVOLCS Earthquake Intensity Scale · **STA/LTA** compares the last second with the last 30 seconds to find sudden shaking · **band-pass** keeps 0.1–25 Hz · **uplink** the service that sends to Firebase · **captive portal** the page a phone opens by itself after joining the Wi-Fi · **claim** a permission on a Firebase account · **NTP** correct time from the internet

# Firebase contract: seismic node ↔ web app ↔ mobile app

**Identical copies live in all three repos:** `SIM/` (the Orange Pi node), `Seismic-web/`, `Seismic_App/`. When you change one, copy it to the other two. Last updated **2026-12-27**.

Project `seismic-monitoring-system`, Realtime Database
`https://seismic-monitoring-system-default-rtdb.asia-southeast1.firebasedatabase.app`.

## Who writes and who reads

| Path | Written by | Read by |
|---|---|---|
| `/readings/{ts}` | **The seismic node** (Orange Pi One + ADXL355, service `seismic-uplink`, code `SIM/uplink/`). Before: an ESP32 + MPU6050. | web `useSeismicData.ts` (`NEXT_PUBLIC_FIREBASE_READINGS_PATH`, default `/readings`); mobile `FirebaseSensorService` (`FIREBASE_READINGS_PATH`, default `readings`) |
| `/wave/{s000…s299}` | the node (the live waveform, last 10 min; needs `firebase.send_wave`) | web `useWave.ts`, mobile `wave_provider.dart` |
| `/events/{start}` | the node (one per detected event, since 2026-12-16; needs `firebase.send_pga_events`) | web `useEvents.ts` (`NEXT_PUBLIC_FIREBASE_EVENTS_PATH`, default `/events`); mobile `FirebaseSensorService` (newest 200, since 2026-12-24) |
| `/sensors/{nodeId}` | the node (heartbeat, every 30 s) | web admin `useSensors.ts` (`SensorStatusPanel`, offline alerts) |
| `/nodeAdmin/{nodeId}` | the node (its admin-page data; needs `firebase.send_admin`) | admins only: web `useNodeReport.ts`, mobile `node_admin_service.dart` |
| `/nodeLabel/{nodeId}` | the node (the location chosen on its own admin page) | web `useLocations.ts`, mobile `FirebaseSensorService` |
| `/locations` | web admin, mobile admin | web `useLocations.ts`, mobile `FirebaseSensorService` |
| `/announcements`, `/announcementLogs`, `/activityLogs` | web admin, mobile admin (shared format, see below) | web, mobile |
| `/alerts` | web admin | web |
| `seismic/history`, `seismic/live` | the OLD ESP32 firmware only | **nobody**: legacy data with broken timestamps (ms since boot, or negative). Safe to delete; a backup is `SIM/seismic-monitoring-system-default-rtdb-export.json` |

## `/readings/{ts}`: the 6 fields, plus optional `pga`

```
/readings/1797165319000
    magnitude : number   # m/s², TOTAL vector |a| INCLUDING gravity (≈ 9.6–9.8 at rest)
    status    : "WEAK" | "MODERATE" | "STRONG"   # < 10.5 / 10.5 to < 12 / ≥ 12
    x, y, z   : number   # m/s², the axes at the peak sample
    timestamp : number   # epoch ms (NTP-synced; the node sends nothing before the sync)
    pga       : number   # OPTIONAL (2026-12-16): gal, 0.1–25 Hz band-pass, gravity removed;
                         # the HIGHEST of the 2-s window. Missing in the first 5 s after the
                         # node starts and in every reading sent before send_pga_events was on.
```

`pga` drives the PEIS intensity (I–X) shown by the node's dashboard and the web app: Worden et al. (2012) PGA → MMI, then PEIS ≈ MMI; thresholds (gal) II 0.8, III 2.9, IV 12.9, V 44.5, VI 83, VII 155, VIII 288, IX 1000 (`SIM/web/ui/assets/js/utils/intensity.js` = `Seismic-web/src/utils/intensity.ts`). The mobile app uses it too since 2026-12-24 (`Seismic_App/lib/core/utils/intensity.dart`); keep the three files in step.

- **Key = the timestamp in ms**, as a 13-digit string. It sorts by time for `orderByKey().limitToLast(500)` (both apps), and a retry overwrites instead of duplicating.
- **Rate:** one reading per 2 s (the peak of the window), and a MODERATE/STRONG reading at once. About 43,000 readings a day (~5–6 MB). After an internet outage the node sends the newest minute first, then catches up on up to 24 h.
- **Exactly these fields:** the rules reject anything else (`pga` is the only optional one). Adding a field means changing **together**: `Seismic_App/database.rules.json`, the mobile model `SeismicData.fromRealtimeDatabase`, the web types (`src/types/index.ts`) and normalizer, and the node (`SIM/uplink/firebase.py reading_record`).
- **Thresholds 10.5 / 12** are hard-coded in both apps (web `src/utils/index.ts`, plus some charts) and in `SIM/config.yaml`. Change all of them together or not at all.
- **Online/offline:** both apps call the sensor offline when the newest reading is more than 60 s old (the mobile app also when it is more than 60 s in the future; it measures with the server's clock, `.info/serverTimeOffset`).

## `/events/{start}`: exactly 9 fields (2026-12-16)

One record per earthquake-like event the node detected (STA/LTA trigger + ≥ 3 s of sustained shaking; knocks are rejected), key = `start` in epoch ms. Written once by the uplink (`SIM/uplink/firebase.py event_record`); events whose time was not NTP-verified are never sent. Events deleted on the node later (e.g. test shakes) stay in Firebase: delete them in the console.

```
/events/1797165300000
    start, end : number   # epoch ms of the trigger
    timestamp  : number   # epoch ms of the strongest second
    pga        : number   # gal, the event's band-limited peak -> PEIS
    magnitude  : number   # that second on the apps' scale (m/s², incl. gravity)
    status     : "WEAK" | "MODERATE" | "STRONG"
    x, y, z    : number   # m/s²
```

The web app's event log, activity trend, Total/Last Event and daily/hourly counts use these, not the readings (as on the node's dashboard). The 500 Hz waveforms stay on the node.

### Switching it on (`SIM/config.yaml` `firebase.send_pga_events`; **ON since 2026-12-18**)

**Done 2026-12-18:** rules published with firebase-admin `setRules` (the live rules were checked identical to the 2026-12-14 version first; backup `C:\keys\rules-backup-2026-12-18.json`; afterwards public read of `/events` 200, anonymous write 401), web app pushed to `main`, `send_pga_events: true` on the node; uplink `ok`, readings carry `pga`, events reach `/events`. The node sends `pga` and `/events` only when this is `true`. **Order:** (1) publish `Seismic_App/database.rules.json` (it accepts `pga` and `/events`; checked 18/18 on the emulator on 2026-12-16), (2) deploy the web app, (3) set `send_pga_events: true` on the node and restart `seismic-uplink`. With the old rules a reading with `pga` is refused and the uplink goes to `auth_error` (nothing is lost: the rows stay pending; set it back to `false`). Before step 3 the web app shows "Waiting for PGA from the node" and an empty event log; the mobile app is unaffected either way.

## `/wave/{slot}`: the live waveform, exactly 4 fields (2026-12-26)

The node's own 0.1–25 Hz X/Y/Z at ~50 samples/s (what its dashboard draws), one record per 2 s. `slot` = `s` + (window number mod 300) in 3 digits, window number = floor(epoch ms / 2000): old records are overwritten, so the path holds only the last 10 minutes (~260 KB).

```
/wave/s042
    t : number   # epoch ms of the first sample
    d : number   # ms from the first to the last sample (evenly spaced)
    k : number   # multiplier: 1 up to 32.7 gal, larger for strong shaking
    v : string   # base64, int16 little-endian: all x, then all y, then all z
                 # m/s² = value × k × 1e-5
```

- **Written by** `SIM/uplink/wave.py` in its own thread: a problem here never delays readings, events or the alarm. After an outage it sends what is still in RAM (10 min), newest first.
- **Read by** the web app (`src/hooks/useWave.ts`, `src/lib/wave.ts`), only while the seismograph is on the screen: `orderByChild('t').startAt(…)`. Without a fresh waveform it draws the 2-s readings as before. The mobile app does the same since 2026-12-26 (`lib/models/wave.dart`, `lib/core/providers/wave_provider.dart`); without a waveform it says "Waiting for the waveform…".
- **Data:** measured ~0.6 KB/s payload from the node plus request headers, ~0.7 KB/s to each viewer (readings included, ~2.5 MB/hour).
- **ON since 2026-12-26.** To set it up again, in this order: (1) publish `Seismic_App/database.rules.json`, (2) deploy the web app, (3) `send_wave: true` in `SIM/config.yaml`, deploy the node, restart `seismic-uplink`. Any wrong order only means the old view.

## `/sensors/{nodeId}`: exactly 6 fields

```
/sensors/banaybanay-01
    name           : string   # "Banaybanay Node 1"
    lastSeen       : number   # epoch ms
    online         : boolean  # false on a clean stop (the web app ignores it, it uses lastSeen ≤ 60 s)
    batteryVoltage : number   # 0 until a battery/solar monitor exists
    solarVoltage   : number   # 0 likewise
    firmware       : string   # "OPi-ADXL355"
```

## `/nodeAdmin`, `/nodeLabel`, `/locations`: the admin pages of the website and the mobile app (LIVE since 2026-12-27)

The admin pages of the website and the mobile app copy the node's own admin page (the node is the reference).

```
/nodeAdmin/banaybanay-01          # admins only; exactly 4 fields
    updated : number   # epoch ms of `status`
    status  : string   # JSON of the node's GET /api/status, every 30 s (without the account email)
    specs   : string   # JSON of GET /api/admin/specs, every 10 min + at once when a requirement's status changes
    summary : string   # JSON {now, day[31], month[], year[]} of GET /api/summary, every 10 min
/nodeLabel/banaybanay-01          # public
    name, place : string
/locations                        # public read, admin write
    saved/{pushId} : { name (1-60), place (1-80) }
    current : string   # a key of `saved`; missing = show /nodeLabel
```

- **Written by** `SIM/uplink/report.py` (about 10 KB in full, 2 KB per 30 s). JSON strings because the database drops null values. A refusal never stops the readings.
- The website and the mobile app share one public location: choosing it in either changes both. It is separate from the node's: the node's dashboard keeps its own label. Write code: `Seismic-web/src/lib/locations.ts` = `Seismic_App/lib/services/location_changes.dart`; keep them in step.
- `/activityLogs` `type` also accepts `location_changed`.
- **ON since 2026-12-27** (backup of the rules before it: `C:\keys\rules-backup-2026-12-27.json`). To set it up again, in this order: (1) publish `Seismic_App/database.rules.json`, (2) deploy the web app, (3) `send_admin: true` in `SIM/config.yaml`, deploy the node. Any wrong order only means empty panels.
- Tested 2026-12-27 on the emulator: 36/36 rules checks.

## Accounts and claims

| Account | Claim | Created by | Used by |
|---|---|---|---|
| `admin@seismic.app` | `admin: true` | `Seismic_App/tools/admin_bootstrap/bootstrap-admin.cjs` | mobile + web admins |
| `sensor-banaybanay-01@seismic.app` | `sensor: true` (never `admin`) | `Seismic_App/tools/admin_bootstrap/bootstrap-sensor.cjs` (`npm run bootstrap:sensor`) | the node, through the Auth REST API. Password only on the Pi: `/var/lib/seismic/firebase-sensor.json` (0600) |

Both scripts need a **service-account key**: keep it OUTSIDE every repo and point `GOOGLE_APPLICATION_CREDENTIALS` at it. Never put a service-account key or a password into an app, the node's repo, or git.

The web API key (`AIzaSyC9…`) is a public identifier, not a secret. It is in `Seismic-web/.env.local.example` and `SIM/config.yaml`. Checked 2026-12-14: it allows REST sign-in from the Pi (no referrer restriction). If someone restricts it to the web domain later, the node can no longer sign in.

## Rules: `Seismic_App/database.rules.json` is LIVE (published 2026-12-14)

**Until 2026-12-14** the deployed rules were fully open (backup: `C:\keys\rules-backup-2026-12-14.json` on the dev PC; to roll back, publish that):

```json
{ "rules": { ".read": true, ".write": true } }
```

So until then **anyone with the database URL could read, change or delete everything** (no sign-in needed; the URL and API key are in the public web bundle and the mobile APK). 

- The node still signs in and sends only the exact fields, so it keeps working unchanged once real rules are deployed.
- **Web admin login uses Firebase Auth** (switched 2026-12-14, `Seismic-web/src/hooks/useAuth.ts`; before, it was a hard-coded test login in localStorage). Sign-in requires the `admin` claim; same account as the mobile app (`admin@seismic.app`) or another one made with `npm run bootstrap`.

### Merged rules (`Seismic_App/database.rules.json`), PUBLISHED 2026-12-14 ~17:28 with firebase-admin `setRules`

Tested on the local Database emulator: 46/46 checks (the node's writes, both apps' reads and writes, attacker writes). After publishing, checked live: public reads 200, anonymous root/`seismic` reads and anonymous writes 401, the node's uplink stays `ok`.

| Path | Read | Write |
|---|---|---|
| `/readings` | public | `sensor` claim only, exactly 6 fields + optional `pga` (number ≥ 0; published 2026-12-18), timestamp ≤ server time + 5 min, no deletes |
| `/wave` | public | `sensor` claim only, exactly 4 fields, slots `s000`–`s299` (**published 2026-12-26**, backup of the rules before it: `C:\keys\rules-backup-2026-12-26.json`) |
| `/events` | public | `sensor` claim only, exactly 9 fields, `end ≥ start`, `start` ≤ server time + 5 min, no deletes (added 2026-12-16, **published 2026-12-18**) |
| `/sensors` | public | `sensor` claim only, exactly 6 fields |
| `/nodeAdmin` | `admin` claim | `sensor` claim only, exactly 4 fields (published 2026-12-27) |
| `/nodeLabel` | public | `sensor` claim only (published 2026-12-27) |
| `/locations` | public | `admin` claim (published 2026-12-27) |
| `/seismic` (old ESP32) | `admin` claim | nobody |
| `/announcements` | public (mobile drafts too: the web dashboard's query reads all) | `admin` claim; the shared format (the older ones are still accepted), fields checked, `createdBy` = own email, `createdAt` never changes |
| `/announcementLogs` | `admin` | `admin`, append-only, `actorUid` = own uid |
| `/activityLogs` | public (the web dashboard shows it) | `admin`, `actor` = own email |
| `/alerts` | `admin` | `admin` |
| anything else | denied | denied |

Notes:
- The old repo file used `numChildren()`, which RTDB rules don't have; it could never deploy. "Exactly these fields" is now `"$other": {".validate": "false"}`.
- Rules validate only new writes; existing data is untouched.
- **Deploy order:** first deploy the web app with the Firebase login (`npm run deploy` in `Seismic-web/`), then the rules. With the new rules, an old web build can't write at all (its fake login is anonymous).
- **Deploy checklist:** copy the console's current rules (rollback), paste the new file in Console → Realtime Database → Rules (or `firebase deploy --only database` from `Seismic_App/`), then check: web dashboard live, web admin login + announcement create/delete, mobile live + announcements, node `python3 -m uplink.main test`.
- The rules forbid deleting readings with the sensor account, so old readings are pruned from the PC: `npm run prune:readings` in `Seismic_App/tools/admin_bootstrap` (`KEEP_DAYS`, default 14; `--dry-run` first; also needs `FIREBASE_PROJECT_ID` and `FIREBASE_DATABASE_URL`). The node keeps the full record on its SD card.

## Announcements: one shared format (2026-12-26)

```
/announcements/{pushId}
    title     : string, 1-120        message   : string, 1-2000
    tone      : "info" | "maintenance" | "warning"
    published : boolean              active    : boolean   # always the same value: "visible to the public"
    createdAt : server time          updatedAt : server time
    createdBy : admin email          # createdAt and createdBy never change on an edit
```

- **Write:** one atomic multi-path `update()` with the announcement, one `/announcementLogs` entry (shown by the mobile admin) and one `/activityLogs` entry (shown by the web admin). Code: `Seismic-web/src/lib/announcements.ts` = `Seismic_App/lib/services/announcement_changes.dart`; keep them in step.
- **Read:** visible = `published`, else `active`; no `tone` = info; no `updatedAt` = `createdAt`. An unreadable record is skipped, never an error.
- **Why two flags:** before 2026-12-26 the mobile app used only `published`/`updatedAt` and the web only `active`/`tone`/`createdBy`, so neither showed the other's notices, and a web record broke the mobile admin list. Writing both also keeps old installed APKs working.
- The rules did not change (they accept these fields since 2026-12-14). Tested on the emulator with the payloads of both apps.
- The Pi's own announcements are separate (its local dashboard only).

## What the node has that Firebase doesn't (yet)

Since 2026-12-16 Firebase can carry PGA (`/readings` `pga`) and the detected events (`/events`), once `send_pga_events` is on. The node's own offline dashboard (Wi-Fi portal at `http://10.0.0.1`) still also shows:
- 500 Hz event waveforms
- the live waveform while `send_wave` is off (see `/wave`)
- day/month/year comparisons
- GPS state
- node health

Bringing any of these to the apps is done as one coordinated change: rules + mobile model + web types + node uplink. The web app uses `pga` and `/events` since 2026-12-16; the mobile app since 2026-12-24.

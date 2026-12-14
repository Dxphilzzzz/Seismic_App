# Firebase contract: seismic node ↔ web app ↔ mobile app

**Identical copies live in all three repos:** `SIM/` (the Orange Pi node), `Seismic-web/`, `Seismic_App/`. When you change one, copy it to the other two. Last updated **2026-12-14**.

Project `seismic-monitoring-system`, Realtime Database
`https://seismic-monitoring-system-default-rtdb.asia-southeast1.firebasedatabase.app`.

## Who writes and who reads

| Path | Written by | Read by |
|---|---|---|
| `/readings/{ts}` | **The seismic node** (Orange Pi One + ADXL355, service `seismic-uplink`, code `SIM/uplink/`). Before: an ESP32 + MPU6050. | web `useSeismicData.ts` (`NEXT_PUBLIC_FIREBASE_READINGS_PATH`, default `/readings`); mobile `FirebaseSensorService` (`FIREBASE_READINGS_PATH`, default `readings`) |
| `/sensors/{nodeId}` | the node (heartbeat, every 30 s) | web admin `useSensors.ts` (`SensorStatusPanel`, offline alerts) |
| `/announcements`, `/announcementLogs` | mobile admin | mobile, web |
| `/announcements`, `/activityLogs`, `/alerts` | web admin | web |
| `seismic/history`, `seismic/live` | the OLD ESP32 firmware only | **nobody**: legacy data with broken timestamps (ms since boot, or negative). Safe to delete; a backup is `SIM/seismic-monitoring-system-default-rtdb-export.json` |

## `/readings/{ts}`: exactly 6 fields

```
/readings/1797165319000
    magnitude : number   # m/s², TOTAL vector |a| INCLUDING gravity (≈ 9.6–9.8 at rest)
    status    : "WEAK" | "MODERATE" | "STRONG"   # < 10.5 / 10.5 to < 12 / ≥ 12
    x, y, z   : number   # m/s², the axes at the peak sample
    timestamp : number   # epoch ms (NTP-synced; the node sends nothing before the sync)
```

- **Key = the timestamp in ms**, as a 13-digit string. It sorts by time for `orderByKey().limitToLast(500)` (both apps), and a retry overwrites instead of duplicating.
- **Rate:** one reading per 2 s (the peak of the window), and a MODERATE/STRONG reading at once. About 43,000 readings a day (~5–6 MB). After an internet outage the node sends the newest minute first, then catches up on up to 24 h.
- **Exactly these fields:** the rules reject a 7th. Adding a field (e.g. PGA in gal, intensity) means changing **together**: `Seismic_App/database.rules.json`, the mobile model `SeismicData.fromRealtimeDatabase`, the web types (`src/types/index.ts`) and normalizer, and the node (`SIM/uplink/firebase.py reading_record`).
- **Thresholds 10.5 / 12** are hard-coded in both apps (web `src/utils/index.ts`, plus some charts) and in `SIM/config.yaml`. Change all of them together or not at all.
- **Online/offline:** both apps call the sensor offline when the newest reading is more than 60 s old (the mobile app also when it is in the future).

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
| `/readings` | public | `sensor` claim only, exactly 6 fields, timestamp ≤ server time + 5 min, no deletes |
| `/sensors` | public | `sensor` claim only, exactly 6 fields |
| `/seismic` (old ESP32) | `admin` claim | nobody |
| `/announcements` | public (mobile drafts too: the web dashboard's query reads all) | `admin` claim; either app's format (`published`/`updatedAt` or `active`/`tone`/`createdBy`), fields checked, `createdBy` = own email, `createdAt` never changes |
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

## ⚠ Known conflict: the two apps write `/announcements` differently (found 2026-12-14, not fixed)

| | web (`useAnnouncements.ts`) | mobile (`lib/services/announcement_service.dart` + rules) |
|---|---|---|
| fields | `title, message, tone, active, createdAt, createdBy` | `title, message, published, createdAt, updatedAt` (rules: exactly these 5) |
| "visible" flag | `active` | `published` (the public query is `orderByChild('published').equalTo(true)`) |
| audit log | `/activityLogs` `{type, message, timestamp, actor}` | `/announcementLogs` `{announcementId, title, action, actorUid, actorEmail, timestamp}` |

Consequences:
- With the repo's rules deployed, **web admin announcement writes would be rejected** (extra `tone`/`active`/`createdBy`, missing `published`/`updatedAt`).
- Each app probably doesn't show the other's announcements.

The export of 2026-12-14 shows one announcement in the mobile format and web activity-log entries. This doesn't affect the node. Fix it (pick one format, migrate, update both apps + rules) as its own task. Until then the rules merge must keep allowing the web format.

## What the node has that Firebase doesn't (yet)

The node's own offline dashboard (Wi-Fi portal at `http://10.0.0.1`) also shows things the apps can't get from the 6-field record:
- PGA in gal (gravity removed, 0.1–25 Hz)
- detected **events** (STA/LTA)
- 500 Hz event waveforms
- a 3-trace live seismograph
- day/month/year comparisons
- GPS state
- node health

Bringing any of these to the apps is a planned **later** step, done as one coordinated change: rules + mobile model + web types + node uplink. Until then the apps treat every reading as an "event" (a known app quirk, documented in `webapp.md` and `mobileapp.md`).

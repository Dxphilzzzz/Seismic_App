# Seismic Monitoring

Flutter companion app for the [Seismic web dashboard](https://github.com/Dxphilzzzz/Seismic-web).

## Dashboard

- "Right now" card and intensity (PEIS) in plain words, in English, Bisaya and Filipino
- Full-screen earthquake alarm with sound at PEIS IV or higher, while the app is open or running in the background
- Ground acceleration (PGA) history, analytics and an X/Y/Z chart
- Log of detected earthquakes, with CSV copied to the clipboard
- Offline screen that says what is broken: the phone's internet, the server or the sensor

The app reads `/readings` and `/events` from the same Realtime Database as the web dashboard. It has no demo mode: without the Firebase settings it only shows a setup message.

## Admin and announcements

The System tab links to a Firebase administrator sign-in. After sign-in, the admin dashboard copies the node's own admin page: Node Status, Node location, Specifications, Period comparison, Analytics, Events, Announcements and Activities. Admins can create, edit, publish, unpublish, or delete announcements. Each change and its audit entry are written atomically to Realtime Database; audit entries include the action, administrator, announcement, and timestamp and are append-only under the database rules. Published announcements appear live on the public dashboard and announcements page.

Firebase Auth (Email/Password) and Realtime Database are required for these features. Create a local `firebase.env.json` in the project root using the Android app values from your Firebase project:

```json
{
  "FIREBASE_API_KEY": "your-api-key",
  "FIREBASE_APP_ID": "your-android-app-id",
  "FIREBASE_MESSAGING_SENDER_ID": "your-sender-id",
  "FIREBASE_PROJECT_ID": "your-project-id",
  "FIREBASE_DATABASE_URL": "https://your-project-default-rtdb.firebaseio.com",
  "FIREBASE_READINGS_PATH": "readings"
}
```

Enable Email/Password sign-in in Firebase Authentication, then run:

```bash
flutter run --dart-define-from-file=firebase.env.json
```

### Local test admin

For testing without creating an account in a real Firebase project, use the Auth and Realtime Database emulators. The static test account exists only in the emulator:

- Email: `test-admin@seismic.local`
- Password: `SeismicTest123!`

Install the Firebase CLI if needed, then start the emulators from the repository root:

```powershell
firebase emulators:start --only auth,database --project demo-seismic-app
```

In another terminal, seed the emulator account and admin claim:

```powershell
$env:FIREBASE_PROJECT_ID = "demo-seismic-app"
$env:FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099"
npm --prefix tools/admin_bootstrap install
npm --prefix tools/admin_bootstrap run seed:emulator
```

Create an ignored `firebase.emulator.env.json` with demo-only Firebase values:

```json
{
  "FIREBASE_API_KEY": "demo-api-key",
  "FIREBASE_APP_ID": "1:123:web:demo",
  "FIREBASE_MESSAGING_SENDER_ID": "123456789",
  "FIREBASE_PROJECT_ID": "demo-seismic-app",
  "FIREBASE_DATABASE_URL": "https://demo-seismic-app-default-rtdb.firebaseio.com",
  "USE_FIREBASE_EMULATORS": "true",
  "FIREBASE_EMULATOR_HOST": "127.0.0.1"
}
```

Run the app with `flutter run --dart-define-from-file=firebase.emulator.env.json`. For an Android emulator, set `FIREBASE_EMULATOR_HOST` to `10.0.2.2`. The app rejects non-demo project IDs when emulator mode is enabled, and the seeding command refuses to run unless the local Auth Emulator host is selected. Never use these test credentials with a production Firebase project.

The default administrator email is `admin@seismic.app`. To create it and grant the `admin: true` custom claim, use the bootstrap tool from a trusted environment with Firebase Admin SDK credentials (Application Default Credentials or `GOOGLE_APPLICATION_CREDENTIALS`):

```powershell
$env:FIREBASE_PROJECT_ID = "your-project-id"
$env:DEFAULT_ADMIN_EMAIL = "admin@seismic.app"
# Set DEFAULT_ADMIN_PASSWORD securely if this account does not exist yet.
npm --prefix tools/admin_bootstrap install
npm --prefix tools/admin_bootstrap run bootstrap
```

The tool creates the account only if missing. For an existing account, it preserves the password and adds the admin claim. Never store service-account credentials or the admin password in the app or repository.

Never assign admin or sensor claims from the app. Deploy [database.rules.json](./database.rules.json) to Realtime Database. Readings are public-read and validated for the web dashboard schema; writes require a trusted Firebase Auth identity with the `sensor: true` custom claim. Announcement writes and audit reads require the `admin: true` claim, while public announcement reads are limited to published entries. Do not put service-account credentials or privileged tokens in the Flutter app or sensor firmware.

The web dashboard's readings schema does not include battery or solar telemetry, so those values remain unavailable for live readings. Sensor status is based on Firebase connection and whether a reading arrived within the last 60 seconds.

## Seismic node (sensor) account

The readings now come from the Orange Pi seismic node (`SIM/` folder). It signs in as its own Firebase user with the `sensor: true` claim. Create that user from a trusted PC, with a service-account key kept outside the repo:

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\outside\repo\service-account.json"
$env:FIREBASE_PROJECT_ID = "seismic-monitoring-system"
npm --prefix tools/admin_bootstrap install
npm --prefix tools/admin_bootstrap run bootstrap:sensor
```

The password is printed once; enter it on the node with `python3 -m uplink.main set-credentials`. About once a week, prune old readings (the node keeps the full record on its SD card):

```powershell
$env:FIREBASE_DATABASE_URL = "https://seismic-monitoring-system-default-rtdb.asia-southeast1.firebasedatabase.app"
npm --prefix tools/admin_bootstrap run prune:readings -- --dry-run
npm --prefix tools/admin_bootstrap run prune:readings
```

`database.rules.json` is the live rule set (published 2026-12-14). Test changes on the emulator and read [FIREBASE_CONTRACT.md](./FIREBASE_CONTRACT.md) before publishing.

## Run

```bash
flutter pub get
flutter run --dart-define-from-file=firebase.env.json
```

The `FIREBASE_PROJECT_ID` and `DEFAULT_ADMIN_EMAIL` PowerShell variables above are for the admin bootstrap script only; they do not configure the Flutter app. The app reads Firebase settings from `firebase.env.json` at launch. Without `--dart-define-from-file`, it only shows a setup message.

Only the chosen language is stored on the phone.

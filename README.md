# Seismic Monitoring

Flutter companion app for the [Seismic web dashboard](https://github.com/Dxphilzzzz/Seismic-web).

## Dashboard

- Live seismic magnitude and intensity status
- Mobile KPI cards and a scrolling sensor waveform
- Analytics for average, peak, minimum, and event frequency
- X/Y/Z accelerometer chart
- Filterable event history with CSV copied to the clipboard
- Battery, solar input, and sensor health panels

The app currently uses a local mock sensor stream for demonstration. Toggle **Demo** on the dashboard to simulate a strong event. The web dashboard connects to Firebase Realtime Database; the Flutter app uses Firebase for admin authentication and public announcements when configured below.

## Admin and announcements

The System tab links to an administrator sign-in. Admins can view live component status and create, edit, publish, unpublish, or delete announcements. Published announcements appear on the public dashboard and announcements page.

Firebase Auth (Email/Password) and Realtime Database are required for these features. Create a local `firebase.env.json` in the project root using the Android app values from your Firebase project:

```json
{
  "FIREBASE_API_KEY": "your-api-key",
  "FIREBASE_APP_ID": "your-android-app-id",
  "FIREBASE_MESSAGING_SENDER_ID": "your-sender-id",
  "FIREBASE_PROJECT_ID": "your-project-id",
  "FIREBASE_DATABASE_URL": "https://your-project-default-rtdb.firebaseio.com"
}
```

Enable Email/Password sign-in in Firebase Authentication, then run:

```bash
flutter run --dart-define-from-file=firebase.env.json
```

The default administrator email is `admin@seismic.app`. To create it and grant the `admin: true` custom claim, use the bootstrap tool from a trusted environment with Firebase Admin SDK credentials (Application Default Credentials or `GOOGLE_APPLICATION_CREDENTIALS`):

```powershell
$env:FIREBASE_PROJECT_ID = "your-project-id"
$env:DEFAULT_ADMIN_EMAIL = "admin@seismic.app"
# Set DEFAULT_ADMIN_PASSWORD securely if this account does not exist yet.
npm --prefix tools/admin_bootstrap install
npm --prefix tools/admin_bootstrap run bootstrap
```

The tool creates the account only if missing. For an existing account, it preserves the password and adds the admin claim. Never store service-account credentials or the admin password in the app or repository.

Never assign admin claims from the app. Deploy [database.rules.json](./database.rules.json) to Realtime Database; it allows public reads only for published announcements and requires the admin claim for all writes. Without Firebase configuration, the app continues to run but shows setup information instead of shared announcements or admin sign-in.

## Run

```bash
flutter pub get
flutter run
```

The local history is stored on-device with Hive.

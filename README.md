# Seismic Monitoring

Flutter companion app for the [Seismic web dashboard](https://github.com/Dxphilzzzz/Seismic-web).

## Dashboard

- Live seismic magnitude and intensity status
- Mobile KPI cards and a scrolling sensor waveform
- Analytics for average, peak, minimum, and event frequency
- X/Y/Z accelerometer chart
- Filterable event history with CSV copied to the clipboard
- Battery, solar input, and sensor health panels

The app currently uses a local mock sensor stream for demonstration. Toggle **Demo** on the dashboard to simulate a strong event. The web dashboard connects to Firebase Realtime Database; this Flutter app does not yet include Firebase configuration or a Firebase data source.

## Run

```bash
flutter pub get
flutter run
```

The local history is stored on-device with Hive.

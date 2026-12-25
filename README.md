# Fixio

Fixio is an AI-powered home services and maintenance platform that connects customers with verified technicians for routine repairs, emergency assistance, transparent pricing, and convenient service booking.

## Getting Started

This project is a starting point for a Flutter application.

### Galli Maps

Supply the public Galli Maps access token at build/run time; do not put it in
source files. In PowerShell, prompt for the token and pass it to Flutter as a
compile-time define:

```powershell
$env:GALLI_MAPS_ACCESS_TOKEN = Read-Host "Public Galli Maps access token"
flutter run "--dart-define=GALLI_MAPS_ACCESS_TOKEN=$env:GALLI_MAPS_ACCESS_TOKEN"
flutter build apk --debug "--dart-define=GALLI_MAPS_ACCESS_TOKEN=$env:GALLI_MAPS_ACCESS_TOKEN"
Remove-Item Env:GALLI_MAPS_ACCESS_TOKEN
```

`FIXIO_API_BASE_URL` can also be supplied with `--dart-define` to select an API
environment. Without a Galli access token, emergency GPS sharing and existing
request flows remain available, while Galli map screens are shown as
unconfigured.

The Galli secret key is not a Flutter configuration value. Keep it on the
Express backend only when documented Galli server APIs are configured.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

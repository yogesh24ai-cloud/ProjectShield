# frontend

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

## Run on an Android phone over USB

From the repository root, start the ProjectShield backend:

```powershell
& .\.venv\Scripts\python.exe -m backend.app
```

Confirm that `http://127.0.0.1:5001/health` responds. Enable USB debugging on
the phone, connect it, and accept the USB debugging authorization prompt.

The Android emulator default is `10.0.2.2`; desktop defaults to `127.0.0.1`.
For a physical phone, the USB script creates an ADB reverse tunnel and passes
the local API address to Flutter. With Flutter and ADB
available, run this from the repository root:

```powershell
.\frontend\run_android_usb.ps1 -DeviceId RZ8N5041GKP
```

The script checks the backend health endpoint, creates the USB reverse tunnel
and launches the app. It puts Flutter's package, Gradle, and temporary caches
under `D:\ProjectShieldFlutterCache`. If more than one device is connected,
pass its ADB ID with `-DeviceId`.

## Project completion and reports

Team members submit completion requests from the workspace Overview tab. The
leader reviews a pending request there; approval records the evaluation and
generates the saved achievement report, while rejection requires a reason.
Evaluation weights are Objectives 15%, Planning 15%, Execution 40%, Final
Quality 20%, and Collaboration 10%. Missing categories reduce the reported
data completeness and remain marked as not assessed.

For a phone on the same Wi-Fi network instead, build/run with
`--dart-define=API_BASE_URL=http://<computer-LAN-IP>:5001`; allow inbound
connections to port 5001 through the computer's firewall.

## Production Android release

Set `API_BASE_URL` to the actual production HTTPS API base URL. Release mode
rejects HTTP, localhost, loopback, and the Android emulator host `10.0.2.2`.
The development defaults therefore cannot be used as release endpoints.

```powershell
Set-Location .\frontend
$ApiBaseUrl = Read-Host "Production HTTPS API base URL"
if ($ApiBaseUrl -notmatch '^https://') { throw "API_BASE_URL must use HTTPS." }
flutter build apk --release "--dart-define=API_BASE_URL=$ApiBaseUrl"
```

Release signing uses a private `frontend\android\key.properties` file (ignored
by Git) and a private keystore. Create the keystore outside the repository:

```powershell
keytool -genkeypair -v -keystore "$env:USERPROFILE\projectshield-upload.jks" -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias projectshield-upload
```

Create `frontend\android\key.properties` with `storeFile` (an absolute path or
a path relative to `frontend\android`), `storePassword`, `keyAlias`, and
`keyPassword`. Gradle refuses release APK packaging unless all values and the
keystore exist; it never falls back to the debug key. Never commit or share
the properties file, keystore, or passwords. Configure a stable
`PROJECTSHIELD_SECRET_KEY` on the backend so access tokens remain valid across
restarts.

The APK output path is
`frontend\build\app\outputs\flutter-apk\app-release.apk`. Install it from the
`frontend` directory with `adb install -r .\build\app\outputs\flutter-apk\app-release.apk`,
then verify login, project loading, and report viewing against the production
backend.

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

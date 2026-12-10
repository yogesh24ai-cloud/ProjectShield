# ProjectShield Netlify test download

This folder is packaged by GitHub Actions after the Flutter checks and debug APK build succeed.

- `index.html` is a small APK download page.
- `ProjectShield-debug.apk` is copied into this folder by the workflow.
- `projectshield_mark.png` is the app's shield mark.

The APK is a **debug/testing build**, not a signed production release. It is compiled with
`API_BASE_URL=http://127.0.0.1:5001`, so it requires the Flask API to be running on the
developer's computer and USB port forwarding to be active:

```powershell
adb reverse tcp:5001 tcp:5001
```

Netlify only serves the static download page and APK. It does not run the Flask backend,
provide a database, or make the local API URL publicly reachable.

For a production APK, first deploy the Flask API and database to a public HTTPS host, set
that HTTPS URL as `API_BASE_URL`, configure the private Android release keystore, and
build a signed release APK. Never commit the keystore or signing passwords.

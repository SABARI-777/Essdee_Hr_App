# Essdee HR

Flutter app for Essdee employees (leave, permission, miss punch, comp off, attendance, evaluation) on a Frappe + HRMS + essdee_attendance backend.

## Flavors

| Flavor | Android app ID | App name | Server config |
|---|---|---|---|
| `staging` | `com.essdeegroups.hr.staging` | Essdee HR (Staging) | `config/staging.json` |
| `prod` | `com.essdeegroups.hr` | Essdee HR | `config/prod.json` |

Both can be installed on one phone. Staging builds show a "STAGING" corner ribbon. `flutter run` without `--flavor` builds staging.

`config/*.json` hold `API_BASE_URL` and `SITE_NAME` and are committed (server addresses are not secret). A prod build refuses to start when `API_BASE_URL` is empty or development logins are included.

`dev_config.json` (gitignored) holds `DEV_USERS` for development logins: mobile `00000`–`00009` with OTP `0000`. Load it before the flavor config so the flavor's server address wins.

## Run and build

```bash
# Develop (pick the same entries in VS Code: Run and Debug)
flutter run --flavor staging --dart-define-from-file=config/staging.json
flutter run --flavor staging --dart-define-from-file=dev_config.json --dart-define-from-file=config/staging.json
flutter run --flavor staging   # sample data, no server

# Release
flutter build apk --flavor staging --release --dart-define-from-file=config/staging.json
flutter build apk --flavor prod --release --dart-define-from-file=config/prod.json
flutter build appbundle --flavor prod --release --dart-define-from-file=config/prod.json   # Play Store
```

Chrome has no flavors: `flutter run -d chrome --web-port 5000 --dart-define-from-file=config/web.json`. A browser cannot set the `Host` header, so web must call the server by the site name (`essdeehr.local`, mapped in `/etc/hosts`) instead of the LAN IP, and the site needs `allow_cors` for `http://localhost:5000`.

## Release signing (Android)

Create `android/key.properties` (gitignored) next to your keystore:

```properties
storeFile=/absolute/path/to/essdee-hr.jks
storePassword=...
keyAlias=essdee-hr
keyPassword=...
```

Without it, release builds are signed with the debug key: fine for testers, not accepted by Play Store.

## iOS

iOS has no flavors yet (needs Xcode on a Mac) and builds as bundle ID `com.essdeegroups.hr`.

## Tests

```bash
flutter analyze
flutter test
```

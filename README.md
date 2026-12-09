# Essdee HR

Flutter app for Essdee employees (leave, permission, miss punch, comp off, attendance, evaluation) on a Frappe + HRMS + essdee_attendance backend.

## Flavors

| Flavor | Android app ID | App name | Server config |
|---|---|---|---|
| `staging` | `com.essdeegroups.hr.staging` | Essdee HR (Staging) | `config/staging.json` |
| `prod` | `com.essdeegroups.hr` | Essdee HR | `config/prod.json` |

Both can be installed on one phone. Staging builds show a "STAGING" corner ribbon. `flutter run` without `--flavor` builds staging.

`config/*.json` hold `APP_FLAVOR`, `API_BASE_URL` and `SITE_NAME` and are committed (server addresses are not secret). `APP_FLAVOR` gives the flavor where `--flavor` does not exist (iOS, web, desktop); on Android it must match `--flavor`. A prod build refuses to start when `API_BASE_URL` is empty or not https, or development logins are included.

`dev_config.json` (gitignored) holds `DEV_USERS` for development logins: mobile `00000`–`00009` with OTP `0000`. Load it before the flavor config so the flavor's server address wins.

Builds with `"REVIEW_DEMO": true` in their config file (all three today) have a review demo login for App Store / Play reviewers: mobile `9999999999` with OTP `1234` never calls the server and runs the app on the offline sample data until logout (`lib/services/auth/review_demo_auth_service.dart`). Put these in the store review notes.

Push notifications use Firebase project `hrms-11a30` (options in `lib/services/push/firebase_options.dart`, so no Gradle plugin and every flavor builds). After login the app registers its FCM token with the server's `frappe_fcm` app (`app_name` `essdee_hr`) and removes it at logout; sample data and the review demo login get no pushes.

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

Release builds need **Java 21**: the Android Gradle Plugin's release lint crashes on Java 17 (`NoSuchMethodError ... List.removeLast`). Install `openjdk-21-jdk` and run `flutter config --jdk-dir=/usr/lib/jvm/java-21-openjdk-amd64`.

Chrome has no flavors: `flutter run -d chrome --web-port 5000 --dart-define-from-file=config/web.json`. A browser cannot set the `Host` header, so web must call the server by the site name (`essdeehr16.local`, mapped in `/etc/hosts`) instead of the LAN IP, and the site needs `allow_cors` for `http://localhost:5000`.

## Release signing (Android)

Create `android/key.properties` (gitignored) next to your keystore:

```properties
storeFile=/absolute/path/to/essdee-hr.jks
storePassword=...
keyAlias=essdee-hr
keyPassword=...
```

Without it, release builds are signed with the debug key: fine for testers, not accepted by Play Store. The upload key is alias `upload`; keep the keystore and its passwords backed up outside the repo: losing them means asking Play Store support to reset the upload key.

## Versions

`version: x.y.z+n` in `pubspec.yaml` sets the app's versionName (`x.y.z`, shown to users) and versionCode (`n`). Raise `n` for every build uploaded to Play Store or App Store; raise `x.y.z` when users should see a new version. Android minSdk is 24 (Android 7.0).

## iOS

iOS has no Xcode flavors yet (needs a Mac) and builds as bundle ID `com.essdeegroups.hr`; pass `--dart-define-from-file=config/prod.json` so `APP_FLAVOR` makes it a prod build.

iOS pushes need, once, on the Apple and Firebase side: the Push Notifications capability on the App ID `com.essdeegroups.hr`, a provisioning profile that includes it, and an APNs auth key (.p8) uploaded to Firebase project `hrms-11a30` (Project settings → Cloud Messaging). `ios/Runner/Runner.entitlements` sets `aps-environment`; Xcode switches it to production when the app is archived for the App Store.

## Tests

```bash
flutter analyze
flutter test
flutter test --platform chrome test/open_file_web_test.dart   # browser-only code, needs Chrome
```

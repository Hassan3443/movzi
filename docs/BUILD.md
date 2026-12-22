# Building the MOVZI client

Two builds come out of `apps/movzi_app`: the APK for Hassan's phone and the web
bundle. Both read the API base URL at build time, so both need the define.

```bash
cd apps/movzi_app
flutter pub get
```

## The APK

```bash
flutter build apk --release \
  --target-platform android-arm64 \
  --dart-define=MOVZI_API_BASE_URL=https://<api-host>/api/v1 \
  --dart-define=MOVZI_DEV=true
```

Output: `build/app/outputs/flutter-apk/app-release.apk`.

`MOVZI_DEV=true` is not optional while there is no SMS gateway. Both halves of
sign-in are compile-time flags on their own side:

- the server only returns the code in the OTP response when it runs with
  `MOVZI_DEV=1`;
- the app only shows the demo door and fills the returned code when it is built
  with `--dart-define=MOVZI_DEV=true`.

A build with the API base but without `MOVZI_DEV=true` has no way in: no text is
sent, no code is displayed, and the demo door is compiled out. That is exactly
the state the first pilot APK was in.

- One arm64 APK, not a split: the pilot phones are arm64, and a split build adds
  `1000 * the ABI index` to the version code, which would stop the version being
  the number in `pubspec.yaml`.
- The version is one value, in `pubspec.yaml`: `version: 1.0.0+2001` is versionName
  `1.0.0` and versionCode `2001`.
- Package id is `com.example.movzi_app` until Hassan picks a real one. Changing it
  means: `namespace` and `applicationId` in `android/app/build.gradle.kts`, and the
  kotlin source directory `android/app/src/main/kotlin/com/example/movzi_app/`.

### Permissions the app declares, and why

| Permission | Why |
| --- | --- |
| `INTERNET` | the API, map tiles, photo upload |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | the driver's position while a job is open |

Nothing else is declared on purpose:

- **Photos** go through the system photo picker and the camera intent
  (`image_picker`), so there is no storage or camera permission to grant. Declaring
  `CAMERA` would make the app ask for it and could break the camera intent on some
  devices.
- **Notifications** would need `POST_NOTIFICATIONS` from Android 13 on, but the app
  has no notification plugin, so there is nothing to notify with. Add the permission
  with the plugin, not before.
- **Background location** is not declared. The position is sent while the driver has
  the job screen open. A background service would need its own permission, a
  foreground-service notification, and a Play Store justification - a decision, not a
  build detail.

### Signing

The pilot builds sign with the debug key. That is deliberate: no keystore belongs in
this repository, and `android/app/build.gradle.kts` points the release build at
`signingConfigs.getByName("debug")`.

When Hassan has a real package id and an upload key, this is the whole change:

1. Create the keystore, once, outside the repo:
   ```bash
   keytool -genkey -v -keystore ~/movzi-upload.jks -keyalg RSA -keysize 2048 \
     -validity 10000 -alias upload
   ```
2. Put the four values in `android/key.properties` (git-ignored):
   ```
   storeFile=/home/<user>/movzi-upload.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```
3. In `android/app/build.gradle.kts`, add a `signingConfigs.release` block that reads
   that file and set `signingConfig = signingConfigs.getByName("release")` in the
   release build type.
4. Keep `android/key.properties` and the `.jks` out of git. Losing the key means
   never updating that app again under the same id.

An `appbundle` for the Play Store is the same command with
`flutter build appbundle` and no `--target-platform` flag.

## The web bundle

```bash
flutter build web --release \
  --dart-define=MOVZI_API_BASE_URL=https://<api-host>/api/v1 \
  --dart-define=MOVZI_DEV=true
```

The same `MOVZI_DEV` note applies: without it a hosted demo has no door either.

Output: `build/web`. Serve that directory as static files; there is no server-side
part to the client.

The fonts land in `build/web/assets/assets/fonts`. Both faces are bundled while
Tajawal is still in the tree: about 1 MB of font files raw, about 0.5 MB gzipped on
the wire. Dropping the unused face from `pubspec.yaml` removes it from both builds.

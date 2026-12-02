# identixia_facesdk (Flutter)

Flutter bindings for **Identixia Face LX 1.3.0-beta.2** (`com.identixia.facesdk.engine` / `IdentixiaFaceEngine`).

- **Channel:** `IdentixiaFaceSdk`
- **Version:** 1.3.0-beta.2
- **Android:** Maven BOM `com.identixia:facesdk-bom:1.3.0` + `facesdk-engine` from `https://maven.pkg.github.com/identixia-IDV/facesdk-android`
- **iOS:** SPM `https://github.com/identixia-IDV/facesdk-ios.git` @ `1.3.0` (product `IdentixiaFaceEngine`)

## Install (app)

```yaml
dependencies:
  identixia_facesdk:
    git:
      url: https://github.com/identixia-IDV/facesdk-flutter.git
      ref: v1.3.0-beta.2
```

Or path dependency while developing:

```yaml
  identixia_facesdk:
    path: ../facesdk-flutter
```

### Android credentials

In `~/.gradle/gradle.properties`:

```properties
gpr.user=YOUR_GITHUB_USER
gpr.key=ghp_...   # read:packages
```

### iOS

`flutter pub get` pulls the Swift package declared in `pubspec.yaml`. Open `ios/Runner.xcworkspace` and build on a device (arm64).

## API surface

`IdentixiaFaceSdk` exposes: `initialize`, `close`, `getStatus`, `getLicense`, `getCapabilities`, `getVersionInfo`, `getMachineCode`, `detect`, `detectLargest`, `extractTemplate`, `compare`, `verify`, `checkLiveness`, `idvCheck`, `identify`, active-liveness (`activeLivenessStart` / `SubmitFrame` / `Cancel` / `GetState` / `GetResult`), and tracker (`trackerCreate` / `Feed` / `SetName` / `Name` / `Lock` / `Unlock` / `Purge` / `TemplateFor` / `Match` / `Save` / `Load` / `Close`).

Images and templates are **Base64** on the bridge; native work runs off the UI thread on a single engine queue.

## Push this repo

```bash
git init
git remote add origin https://github.com/identixia-IDV/facesdk-flutter.git
git add .
git commit -m "Face LX 1.3.0-beta.2 Flutter bindings"
git push -u origin main
git tag v1.3.0-beta.2 && git push origin v1.3.0-beta.2
```

## Demo

[face-recognition-liveness-sdk-flutter](../../New_APPs/face-recognition-liveness-sdk-flutter)
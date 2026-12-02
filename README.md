# identixia_facesdk (Flutter)

Flutter **bindings only** for **Identixia Face SDK 1.3.0-beta.4**.

Natives are **not** vendored here. Update Face SDK by releasing `facesdk-android` / `facesdk-ios`; this repo stays a thin channel bridge.

| Layer | Package |
| --- | --- |
| Android engine | Maven `com.identixia:facesdk-bom:1.3.0` + `facesdk-engine` ([facesdk-android](https://github.com/identixia-IDV/facesdk-android)) |
| iOS engine | SPM [facesdk-ios](https://github.com/identixia-IDV/facesdk-ios) `@ 1.3.0` → product `IdentixiaFaceEngine` |
| This binder | `identixia_facesdk` **1.3.0-beta.4** |

## Install (app / demo)

```yaml
dependencies:
  identixia_facesdk:
    git:
      url: https://github.com/identixia-IDV/facesdk-flutter.git
      ref: v1.3.0-beta.4
```

### Android credentials

```properties
# ~/.gradle/gradle.properties
gpr.user=YOUR_GITHUB_USER
gpr.key=ghp_...   # read:packages
```

### iOS

Bindings live in this repo; the engine is **`facesdk-ios` @ 1.3.0** (`IdentixiaFaceEngine`) via `ios/identixia_facesdk/Package.swift` when Flutter **Swift Package Manager** is enabled (default on recent Flutter).

Do **not** commit `ios/Frameworks/` or `ios/Vendor/`. Open `ios/Runner.xcworkspace` and build on a physical **arm64** device.

## API

Channel `IdentixiaFaceSdk`: `initialize`, `close`, `getStatus`, `getLicense`, `getCapabilities`, `getVersionInfo`, `getMachineCode`, `detect`, `detectLargest`, `extractTemplate`, `compare`, `verify`, `checkLiveness`, `idvCheck`, `identify`, `activeLiveness*`, `tracker*`.

Default match **0.80**, liveness **0.50**.

## Demo

[face-recognition-liveness-sdk-flutter](https://github.com/identixia-IDV/face-recognition-liveness-sdk-flutter)

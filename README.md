# iOS crash when `getColors()` finishes after a React Native reload

Minimal reproduction for [react-native-image-colors #119](https://github.com/osamaqarem/react-native-image-colors/issues/119) using the unmodified npm release `react-native-image-colors@2.7.0`.

[App.tsx](./App.tsx) starts an uncached image request and calls Expo's `reloadAppAsync()` 300 ms later. A loopback server in [AppDelegate.swift](./ios/ColorLifetime/AppDelegate.swift) returns a valid 48 × 48 red PNG after about three seconds. This lets the original request finish after the reload without relying on an external image server.

Reproduced in 3 of 3 automated runs on an iPhone 15 running iOS 27.2 with Expo 58.1.5, React Native 0.88.2 and a Release build. The automated runs used the same handler as the button.

## Build

Use Node.js 24, CocoaPods and Xcode on macOS. This sample requires a native iOS build because Expo Go does not include the native module or the local server. Run these commands from the repository root.

```sh
npm ci --ignore-scripts --no-audit --no-fund
cd ios
RCT_USE_RN_DEP=1 RCT_USE_PREBUILT_RNCORE=1 pod install
open ColorLifetime.xcworkspace
```

1. In Xcode, select the **ColorLifetime** target and your iPhone. Under **Signing & Capabilities**, choose your development team and a unique bundle identifier.
2. In **Product → Scheme → Edit Scheme → Run → Info**, set **Build Configuration** to **Release** to use bundled JavaScript.
3. Run once to install the app, then stop the debugger.

## Reproduce

1. Launch the app directly on the phone with `PNG_TEST` unset.
2. Tap **Fetch and reload** once.
3. Wait five seconds without tapping again.

**Expected** — The app stays open and can handle new requests.

**Observed** — The app exits with `SIGABRT` when the original download finishes. The crash reports point to `swift_unownedRetainStrong` in the [URLSession callback](https://github.com/osamaqarem/react-native-image-colors/blob/d4a0c5f713af4cb68e3fb6e2e1295db89bcd5d7b/ios/ImageColorsModule.swift#L158-L171).

The server listens on `127.0.0.1:48763`. If you copy only `App.tsx` into another native Expo app, replace the URL with an HTTPS endpoint that delays a valid PNG for about three seconds. An immediate response can miss the race.

## Optional repeatable checks

In Xcode, set `PNG_TEST` under **Edit Scheme → Run → Arguments → Environment Variables**. Start each case from Xcode in a fresh process and filter the console by `PNG_TEST`. No tap is needed.

| Value | Behavior |
| --- | --- |
| `reload` | Run the button handler once with the delayed PNG. This reproduces the crash on the affected build. |
| `control` | Fetch the same PNG without reloading. Look for `js resolved red` in the console when `result.background` is `#FF0000`. The screen color stays unchanged. |
| `early` | Return the PNG immediately so it can arrive before the reload. No crash was observed. |
| `bad` | Return invalid image data three seconds after the request. No crash was observed. |

[index.js](./index.js) checks the mode on each JavaScript startup. The server sends the auto-run command only to the first runtime, so a reload cannot start a second test.

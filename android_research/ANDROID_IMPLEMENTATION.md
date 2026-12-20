# MA Proxy — Android implementation & release build (task-4)

> Historical note: this document describes the 1.1.0 Android integration. The current 1.2.0 build instructions are in `README.md` and `thin_vpn/README.md`.

Status: **integrated and built** (2026-12-19). Shared app files are frozen after the edits listed
below. This document complements `REPORT.md` (recon/feasibility); the architecture chosen is the
single in-process Hiddify core + thin foreground `VpnService` described there as the minimal-diff
option.

## Final deliverables

| File | Bytes | MiB | SHA-256 | ABI / versionCode |
|---|---|---|---|---|
| `dist/MA-Proxy-android-1.1.0-arm64.apk` | 61,752,058 | 58.89 | `077F9DEF92A1CE80DCB9D9A3CE83744ACE2382555F75F34311A65F05364D2535` | `arm64-v8a` / 2002 |
| `dist/MA-Proxy-android-1.1.0-armv7.apk` | 59,449,052 | 56.70 | `C2596A62D766E02316A77BF8AF65AC8ECAF919553FA23DF433CFBE7005463902` | `armeabi-v7a` / 1002 |

Both: `applicationId com.maproxy.app`, `versionName 1.1.0`, `minSdk 24`, `targetSdk/compileSdk 36`,
label **MA Proxy**, own brand adaptive + legacy icons, **debug off** (release AOT), signed with
`CN=MA Proxy, OU=Android, O=MA Proxy, L=Moscow, C=RU` (APK Signature Scheme v2; certificate
SHA-256 `a7ec056c5a2a5fae97d630f860f3178c1fa75ce312b3a014b5f5f3813158bc5f`).

Produced by:

```powershell
$env:JAVA_HOME='D:\tools\android-jdk21'
$env:ANDROID_HOME='D:\tools\android-sdk'; $env:ANDROID_SDK_ROOT='D:\tools\android-sdk'
$env:GRADLE_USER_HOME='D:\tools\android-gradle-home'
$env:PATH="$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\cmdline-tools\latest\bin;$env:PATH"
cd D:\Programs\DSH-Portable\workspace\vpn\thin_vpn
flutter build apk --release --split-per-abi --target-platform android-arm64,android-arm
# → build/app/outputs/flutter-apk/app-arm64-v8a-release.apk  (58.9 MB)
#   build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk (56.7 MB)
```

Build timing: first JDK-21 build 514 s (Kotlin compile of all modules + `jni`/`path_provider_android`
native-asset compile for 2 ABIs + lintVital), incremental rebuild 79 s. `CMake 3.22.1` was
auto-installed into the SDK by the native-assets step.

### Toolchain changes since REPORT.md

- **JDK 21 is required for the release build**: `D:\tools\android-jdk21`
  (Temurin 21.0.13.1+2; downloaded/extracted from the Adoptium API). AGP 9.3.1's lint calls Java 21
  APIs (`List.removeLast`) and crashes `lintVitalRelease` on JDK 17. Hiddify's CI pins JDK 21 for
  the same reason. JDK 17 remains fine for debug probes; use JDK 21 for release/lint.
- `android/gradle.properties`: `org.gradle.jvmargs=-Xmx2g ...`, `org.gradle.workers.max=2`,
  `kotlin.daemon.jvmargs=-Xmx1024m ...`, **`kotlin.incremental=false`**. Without the last flag,
  plugin-module Kotlin compilation on this toolchain/filesystem failed deterministically with
  `Could not close incremental caches ... class-fq-name-to-source.tab ...`.
- `path_provider_android` 2.3.2 is Dart-only and uses `jni`/`jni_flutter` (JNI native assets), so
  the first Android build compiles native JNI code for each ABI; that is why the first build takes
  minutes. `tray_manager`/`window_manager` are not Android plugins (no registration/usage); their
  transitive `nativeapi` adds `libcnativeapi.so` (~1.4 MB) to the APK.

## Verified

- `flutter analyze --no-fatal-infos`: **no errors or warnings** (only pre-existing infos such as
  `avoid_print`/deprecated `tray_manager` API in untouched files).
- `flutter test`: **6/6 pass** (Windows `AppSettings`/`buildHiddifySettingsJson` behavior unchanged).
- Release APKs: `apksigner verify` → `Verifies`, v2 scheme, signer `CN=MA Proxy`;
  `zipalign -c -P 16 4` → `Verification successful`; `aapt2 dump badging` → package/label/SDK/ABI
  as above; merged manifest contains `MaVpnService` with `BIND_VPN_SERVICE`,
  `foregroundServiceType=0x40000000` (`specialUse`), `PROPERTY_SPECIAL_USE_FGS_SUBTYPE=vpn`,
  `SUPPORTS_ALWAYS_ON=true`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, `QUERY_ALL_PACKAGES`,
  `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE(_SPECIAL_USE)`, `INTERNET`, `ACCESS_NETWORK_STATE`,
  `usesCleartextTraffic=false`, `allowBackup=false`; adaptive icon `mipmap-anydpi-v26` + mdpi–xxxhdpi
  PNGs, vector notification icon, brand navy splash.
- APK contents: `lib/<abi>/libhiddify-core.so` (149.3 MB → 47.7 MB deflated arm64; 136.5 → 45.9 MB
  armv7), `libapp.so`, `libflutter.so`, `libcnativeapi.so`, `libdartjni.so`; all ELF `LOAD` segments
  aligned to `0x4000` or `0x10000` (16 KB page-size compatible); `extractNativeLibs=true` (libs
  compressed, extracted at install). `classes.dex` contains `MaProxyPlugin`, `MaVpnService`,
  `MaPlatform`, `MainActivity`, generated registrant, `FileSelectorAndroidPlugin`, `JniPlugin`,
  `JniFlutterPlugin`; generated registrant includes `file_selector_android`, `jni`, `jni_flutter`
  (`path_provider_android` is a Dart plugin via JNI, no registrant entry). Final binary contains
  the latest native/Dart symbols (`isVpnRunning`, `POST_NOTIFICATIONS request failed`, `vpnStopped`,
  `isIgnoringBatteryOptimizations`, `com.maproxy.app/method|events`).

## Architecture as implemented

- **One in-process Hiddify core** (natively, app process): `MaProxyPlugin.setup` →
  `Mobile.setup(SetupOptions{mode=3 insecure, listen=127.0.0.1:<free port>}, MaPlatform)`;
  Dart `AndroidCoreEngine` (extends `CoreEngine`) uses the existing generated gRPC client for
  parse/fetch/changeHiddifySettings/start/stop/status/groups/system info/select/urlTest.
- **Thin foreground `VpnService`**: `MaVpnService` (specialUse FGS, persistent RU/EN notification
  with Disconnect action) owns VPN consent and the TUN. `MaPlatform.openTun` →
  `MaVpnService.openTun(TunOptions)` builds the `VpnService.Builder` (addresses, DNS, routes,
  excludes, per-app allowlist, HTTP proxy) and returns the fd; `autoDetectInterfaceControl` →
  `protect(fd)`. `MaPlatform` also provides `getInterfaces()`, default-network callback monitor,
  `findConnectionOwner` (API 29+), `systemCertificates` (AndroidCAStore), and a
  `LocalDNSTransport` (`DnsResolver.rawQuery` on API 29+, `Network.getAllByName` fallback) so
  `direct-dns-address: local` works.
- **Lifecycle**: connect = (re)start core + start foreground service + gRPC
  `start(StartRequest(configContent, configName))`; disconnect = gRPC stop → `stopVpn` → close TUN
  → `Mobile.close(3)` → close channel (matches "fresh core per connection"). `Mobile.setCoreStoppedListener`
  → event `coreStopped` → `AndroidCoreEngine.onExit` → controller auto-recovery. Notification
  Disconnect / system revoke → event `vpnStopped` → `main.dart` calls `controller.disconnect()`
  (no recovery loop). Orphan tunnel from a previous Dart engine is cleaned at Android startup and
  at core setup (`isVpnRunning`).
- **Per-app**: Settings → Applications lists installed launcher apps via `PackageManager`
  (`MaProxyPlugin.listApps`), stores package names in `AppSettings.perAppPackages`; `MaVpnService`
  applies `addAllowedApplication` (INCLUDE only, self excluded) from native prefs. The core config
  on Android omits `route-rule`/`find-process`; `buildHiddifySettingsJson` sends
  `region: 'ru'` for ruDirect and `'other'` for allProxy. Windows per-app routes are unchanged.
- **Background/battery**: first launch after first frame shows a RU/EN dialog (title/body/buttons +
  "Android will show a system confirmation dialog"), calls
  `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` for `package:com.maproxy.app`, remembers the prompt
  in native prefs (`maproxy_vpn/battery_prompt_shown`), and if still optimized after returning
  shows a follow-up with "Open settings" (`ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`). Settings
  has an Android-only "Фоновая работа VPN" card (status + Allow/Settings). Notification permission
  is requested before VPN consent on Android 13+ (non-blocking). `MaVpnService` is `START_NOT_STICKY`
  with `startForeground` immediately and a persistent notification; the process stays alive in
  background while connected.
- **Auto-update**: the controller's periodic timer runs while the Dart isolate lives (kept alive by
  the foreground service when connected, also while merely backgrounded); startup catch-up
  (`checkStale`) runs on next open if the process was not running. No native scheduler/WorkManager.

## Files

New:
- `thin_vpn/android/**` — Gradle host (AGP 9.3.1/Gradle 9.5.0, Kotlin 2.4.20, namespace/applicationId
  `com.maproxy.app`), `app/libs/hiddify-core.aar` (216 MB, unmodified release AAR), manifest,
  brand icons/splash, `app/maproxy-release.jks` + `android/key.properties` (local delivery
  signing configuration; secrets are not stored in the repository), Kotlin
  `app/src/main/kotlin/com/maproxy/app/{MainActivity,MaProxyPlugin,MaPlatform,MaVpnService}.kt`.
- `thin_vpn/lib/android/{android_bridge,android_core_engine,android_apps,battery_prompt}.dart`.

Changed shared files:
- `lib/main.dart` (Android `_runAndroid` entrypoint; `MaProxyApp.navigatorKey`; battery prompt
  post-frame; `vpnStopped`→`disconnect`; Windows branch untouched).
- `lib/app_paths.dart` (`forAndroid` via `path_provider` support dir, same `portable_data/core`).
- `lib/app_controller.dart` (`AndroidCoreEngine` selection; `isAndroid`; autostart guard;
  `configureAndroid` in `_ensureSettingsApplied`/`setLanguage`; `addPerAppPackages`/
  `removePerAppPackage`).
- `lib/hiddify_settings.dart` (`perAppPackages` + JSON; Android region/no route-rule/find-process;
  Windows output unchanged — tests pass).
- `lib/l10n.dart` (add-only keys: `battery*`, `appPickerSearchHintAndroid`,
  `appPickerLoadErrorAndroid`).
- `lib/ui/settings_page.dart` (Android battery card; autostart card and "open data folder" hidden
  on Android; per-app tiles list packages with labels), `lib/ui/dialogs.dart` (Android package
  picker via PackageManager; no exe browse; broad `*/*` import file filter on Android).
- `README.md`, `THIRD_PARTY_NOTICES.md` (Android architecture/build/licence sections; GPLv3 AAR
  notice, no Hiddify branding), `test/zz_live_probe.dart` (removed one unused import),
  `android/.gitignore` (`.kotlin/`).
Untouched: `lib/core_engine.dart`, `lib/models.dart`, `pubspec.yaml`, `windows/**`,
`windows/runner/**`, `lib/windows_*.dart`, `lib/tray_service.dart`.

## Not verified (no device/emulator available)

- Actual VPN consent flow, `Builder.establish()`, `protect(fd)`, gRPC `start` → TUN up, traffic,
  DNS (`LocalResolver`), RU-direct rule-set download from GitHub, IPv6-only networks, per-app
  allowlist behavior, notification Disconnect, `onRevoke`, battery dialog intents on OEM ROMs,
  Doze/background survival, `path_provider`/JNI on device, file import via Android document picker,
  safe-area/back-button look, and Windows build (lead verified independently: 6/6 tests, tray/resume
  OK).
- No native scheduling for auto-update when the process is dead; no boot receiver/always-on/tile;
  VPN drops if Android kills the process; reopening after swiping the task away cleans the orphan
  tunnel and starts disconnected.
- mTLS modes (1/2) are not used: localhost gRPC is plaintext (mode 3), as on Windows; if a device
  test shows a problem with single-core TUN delegation, fall back to the Hiddify-proven fg/bg
  two-core split from `REPORT.md` (§4.7).

## Device test checklist

1. `adb install -r dist/MA-Proxy-android-1.1.0-arm64.apk` (or armv7).
2. First launch: battery prompt RU/EN → Allow → system dialog → Settings card flips to green;
   "Not now" path remembered. Check `adb shell dumpsys deviceidle whitelist | grep maproxy`.
3. Add subscription / import file; parse, nodes, auto-best, manual ping, protocol chips.
4. Connect: VPN consent dialog, persistent notification ("VPN активен" / "VPN active"), TUN up;
   check `adb shell dumpsys connectivity | grep -i tun`, traffic counters, server selection.
5. Background/screen-off: home + power button; confirm VPN stays up, notification persists,
   traffic continues; log `adb logcat -s MaVpnService MaProxyPlugin MaPlatform`.
6. Per-app: enable, pick apps (e.g. browser), connect; selected app proxied, other app direct;
   RU sites direct. `allProxy` variant.
7. Notification Disconnect and system revoke → UI settles disconnected, core stopped.
8. Hourly auto-update while connected/backgrounded and startup catch-up; manual ping.

# MA Proxy

A small Windows and Android VPN client built as a thin Flutter UI over
[Hiddify-core](https://github.com/hiddify/hiddify-core) 6.2.1.
Version **1.7.0** (Windows and Android). The Android build lives in `android/`
and `lib/android/`; see the Android section below.

## Release artifacts

Prebuilt files are in `dist/`:

- `MA-Proxy-portable-win64.zip` — portable Windows build 1.7.0 (unpack anywhere;
  data stays in `portable_data` next to `MAProxy.exe`).
- `RELEASE-1.7.0.md` — SHA-256 hashes, installation notes and Windows changes.
- `MA-Proxy-android-1.7.0-arm64.apk` — **primary/recommended compact build** for 64-bit ARM phones
  (Realme GT Master Edition, Xiaomi/Redmi/Poco, Samsung Galaxy; Android 7.0+):
  native libraries are compressed in the APK and extracted at install time; the
  download is only about 58 MB.
- `MA-Proxy-android-1.7.0-arm64-uncompressed.apk` — optional larger arm64 build
  (about 158 MB) with native libraries stored uncompressed for a faster first start.
- `MA-Proxy-android-1.7.0-universal.apk` — one APK for 64-bit and 32-bit ARM
  phones (smaller download; native libraries are extracted on install).
- `RELEASE-ANDROID-1.7.0.md` — Android changes, install guide and hashes.
- `install-android.bat` — optional ADB installer helper (needs USB debugging).

The earlier 1.2.0 Android APK was tested on an Android 11 x86_64 emulator build with
the same Dart/Kotlin code; the ARM64 binary / OEM background permissions still
need a run on the phone (see the release notes).

## Current features

- Import a subscription from the clipboard, a URL, or a file.
- Keep several subscriptions, all active at once; their servers are merged.
- Delete or disable a subscription manually, refresh URL subscriptions.
- Connect with the full traffic route (TUN), with the app started as
  administrator. UAC is requested on a manual launch; the autostart task runs
  elevated at logon without a UAC prompt.
- Quality auto-selection: MA Proxy selects a concrete node instead of relying on
  Hiddify's provisional `lowest` group pick (which keeps the first responder for
  30 seconds). Quality ranking is always on: each reachable node gets the
  equal-weight average of two normalized values, download speed / best speed
  and lowest ping / node ping. A slightly faster node with twice the ping
  therefore loses to the balanced node. Until a node has its own speed result
  it uses a neutral 0.5 speed prior, so a single measured first node (often
  Mieru) cannot win by default against lower-ping unmeasured nodes. Until speed
  data exists the app falls back to the lowest latency. The speed round waits
  for URL-test delays of all selectable nodes (up to 30 s), then tests up to
  twelve nodes plus the current one. Later updates use 15% quality-score /
  10 ms-or-10% latency hysteresis. After a successful manual or automatic
  subscription check the app re-runs URL and speed tests; for 90 seconds it may
  switch on a strict score improvement without the 15% margin, and leaves the
  current node alone when it is already best. Choosing a server manually turns
  auto-select off and persists both the flag and the chosen node across
  restarts. On cellular with the mobile profile, UDP-only protocols
  (Hysteria/Hysteria2/TUIC/WireGuard/Juicity/ShadowQUIC) are eligible only after
  a fresh download-speed measurement. Manual server selection and protocol
  filter chips remain available; Auto-select ("Auto (best)") can be switched off.
- Resilience controls (Settings → Resilience): Android mobile profile
  (URL tests every 60 s, 5-minute speed rounds, immediate
  re-test on network handover, 15-minute speed rounds otherwise), configurable
  Russian URL check (default `https://ya.ru/robots.txt`), experimental TLS
  fragmentation + mixed-case SNI, and a compact Diagnostics dialog with current
  network, per-node delay/speed, last check and subscription retry state.
  Real download probing uses Hiddify SpeedTest (`speed.cloudflare.com`); URL
  availability checks use the configured Russian address only.
- Engine & compatibility settings:
  - WARP chain: optional `extra_security` or `unblocker` hop using a free
    Cloudflare WARP account registered by the core; modes `warp_auto`, `warp`
    (WireGuard), `warp_awg` (AmneziaWG) and `warp_masque`. `unblocker` is the
    recommended role for the bridge topology (route-01 keeps its RU-direct
    routing); `extra_security` hides destinations from route-01.
  - Xray-compatible parsing flag (`use-xray-core-when-possible`).
  - Extended TLS tricks: fragment size/sleep, mixed-case SNI, ClientHello
    padding with size range, SNI spoof with method (wrong-sequence,
    wrong-checksum, wrong-ack, wrong-md5, wrong-timestamp, fake-ttl) and TTL.
  - Protocol labels for DNSTT, MasterDNS, Soar, AmneziaWG, WARP, GooseRelay,
    Psiphon, Sudoku; transport suffixes for VLESS · XHTTP/mKCP/XDRIVE.
  - DNS tunnel preparation: DNSTT/MasterDNS/Soar hidden helpers are excluded
    from the selectable node list, the visible backend is labeled as the tunnel,
    and a manual emergency selector is available in Settings. DNS tunnels are
    excluded from the normal auto-quality ranking while any ordinary node has a
    working URL-test delay, but remain the fallback when none does.
- Manual ping check ("Проверить пинг" on the Servers tab) re-tests all servers
  of the active subscriptions.
- Russian domains direct, everything else through the selected proxy, or
  "all domains through the proxy" (including Russian sites) in Settings.
- Subscription auto-update: URL subscriptions are refreshed in the background,
  once an hour by default; the interval is configurable in Settings (off,
  30 min, 1 h, 3 h, 6 h, 12 h, 24 h). Snapshot subscriptions imported from a
  file or the clipboard can be given a link in the Subscriptions sheet.
- Calm traffic card: no graphs or hover tips; the download/upload speed and
  total traffic are refreshed every 2 seconds with a short gentle transition.
  The speed is the real channel rate over the last 2-second window, eased
  with an exponential average (65 % new / 35 % previous), and totals come
  from the core's exact byte counters. The Home header uses the updated MA Proxy
  wordmark (both M and A gradient, «Proxy» text) with the
  «MAX ANONIM PROXY» motto aligned to its exact width.
- Selectable DNS for foreign traffic (Cloudflare, Google, Quad9, AdGuard or a
  custom address).
- Per-app allowlist: only the chosen applications go through the proxy;
  Russian domains grow direct for everyone. The allowlist uses Hiddify-core
  route rules and Windows process matching.
- Autostart at logon (Task Scheduler, highest run level), on by default, with
  automatic connection after logon when active servers are available. Manual
  launches and logon launches with autostart disabled never auto-connect; a
  logon launch without usable servers stays idle in the tray. If
  Windows refuses task creation, the app falls back to a Startup-folder entry
  or the HKCU Run key; those start the app non-elevated, so Windows shows UAC
  once at logon. The task allows starting on battery power and has no 72-hour
  execution limit. A `MA Proxy.lnk` shortcut in the Startup folder targets
  MAProxy.exe (`--autostart`), so Windows' "Startup apps" list shows MA Proxy's
  own name and icon. The exe manifest is asInvoker: a non-elevated shortcut
  launch delegates to the elevated Task Scheduler task (no UAC), while a manual
  launch self-elevates via ShellExecute "runas". Upgrading removes the legacy
  `MA Proxy.cmd` launcher and its StartupApproved entry;
  if both the logon trigger and the launcher fire, the duplicate exits
  quietly. At logon the app comes up in the system tray, not as an open
  window, and connects automatically.
- Closing the window hides the app to the system tray; the tray menu opens
  the window, connects/disconnects the VPN, or quits. The VPN keeps running
  while the window is hidden.
- Sleep/resume: when Windows wakes from sleep the app drops the stale TUN and
  core process (restoring direct connectivity immediately) and rebuilds the
  tunnel with a fresh core if it was connected. A stuck or dead core is also
  detected and recovered automatically, and a failed connect always tears the
  core down so no stale tunnel can block the network.
- Interface in Russian or English (Settings → Language); Russian is the
  default.
- "Поток" brand identity: logo and wordmark in the interface, gradient
  accents, light and dark themes, animated tab transitions.
- Animations pause while the window is hidden, minimized or unfocused; the
  core process exits when the VPN is off, so an idle tray app stays light.
- On launch the window is sized to the Home content (~440 × 804 logical) so
  the Home screen fits without inner scrolling; longer pages scroll normally.
- Portable: all data is kept in `portable_data` next to the executable.
- Single instance: starting the app again restores the running window.

## Build

Requirements: Flutter 3.50.3, Visual Studio Build Tools 2026 with the C++
workload, Windows SDK 10.0.26100, Git. On the current development machine Flutter is at
`D:\tools\flutter`; run `. .\scripts\dev-env.ps1` from the workspace root to load the
toolchain environment.

```powershell
. .\scripts\dev-env.ps1
cd thin_vpn
flutter pub get
flutter build windows --release
```

From the workspace root, `.\scripts\build-windows.ps1` builds the release and packages
`dist\MA-Proxy-portable-win64.zip` (root `MA Proxy/`, without `portable_data`, with docs).

The Hiddify-core engine binaries are in `core/win64` and are copied next to
the executable by the build.

`MAProxyCore.exe` is the unmodified Hiddify-core 6.2.1 engine binary with only
its Windows version resources and icon replaced (so Task Manager shows
"MA Proxy Core Engine" with the MA Proxy icon instead of the Hiddify branding).

Run the app from a normal local folder (for example
`D:\Programs\VPN\MA Proxy`). A sandboxed workspace can start executables at
low integrity, where TUN and autostart writes are denied. If the app detects
a restricted token it asks Windows to relaunch itself with administrator
rights; when that is not possible it shows a hint to run it from a normal
folder or as administrator.

## Android

The same Flutter UI and core code builds an Android APK. `android/` is the Flutter
Android host; `lib/android/` is the Dart bridge (`AndroidCoreEngine` + MethodChannel
`com.maproxy.app/method`).

Architecture: one in-process Hiddify core (`Mobile.setup`, plaintext localhost gRPC)
runs in the app process; a foreground `MaVpnService` (`foregroundServiceType=specialUse`,
persistent notification) owns the `VpnService` consent and the TUN, and opens it when
the core runs `StartRequest(configContent)`; the per-app allowlist is applied natively
(`VpnService.Builder.addAllowedApplication` with Android package names). MA Proxy
talks to its core over `127.0.0.1`.

Requirements: JDK 21 (AGP 9.3's lint uses Java 21 APIs; JDK 17 crashes lintVital),
Android SDK (platform 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358, CMake 3.22.1),
Flutter 3.50.3. On this machine: JDK 21 at `D:\tools\android-jdk21` (Flutter is pinned to it with
`flutter config --jdk-dir`), SDK at `D:\tools\android-sdk`, cache at `D:\tools\android-gradle-home`.
The root `scripts\dev-env.ps1` sets `JAVA_HOME`, `ANDROID_HOME` and `GRADLE_USER_HOME`.

Build:

```powershell
. .\scripts\dev-env.ps1

# 1) arm64 only, uncompressed native libs (extractNativeLibs=false), fast install
$env:MA_ABI='arm64'; $env:MA_LEGACY_PACKAGING='false'
flutter build apk --release --target-platform android-arm64

# 2) universal arm64 + armeabi-v7a, compressed libs (smaller download)
$env:MA_ABI='all'; $env:MA_LEGACY_PACKAGING='true'
flutter build apk --release --target-platform android-arm64,android-arm
```

With `MA_ABI=arm64`, AGP also keeps only the arm64 Hiddify-core library (the AAR
ships arm64-v8a, armeabi-v7a, x86 and x86_64; `MA_ABI` selects/excludes them).
Gradle output: `build/app/outputs/flutter-apk/app-release.apk` (not split-per-abi,
so the versionCode is a normal `2000 + build number`, here 2017 for 1.7.0).

AGP 9 writes v2/v3 signatures only. The release script `..\scripts\build-android.ps1`
then re-signs each APK with `apksigner` using the same `key.properties` keystore to add
the JAR (v1) signature while preserving v2/v3, and verifies all schemes plus
`zipalign -P 16`. Run it from the workspace root:

```powershell
.\scripts\build-android.ps1
```

- `android/app/libs/hiddify-core.aar` — unmodified Hiddify-core 6.2.1 Android library
  (see `THIRD_PARTY_NOTICES.md`); arm64/armv7 are packaged, x86/x86_64 are excluded.
- Release signing: `android/key.properties` → `android/app/maproxy-release.jks`
  (`maproxy`; local secrets in `key.properties`, ignored by Git). The signing certificate is
  preserved for update continuity; passwords were rotated on 2026-12-20. Do not replace the
  keystore without an update migration plan; for a new store channel use Play App Signing.
- APKs are signed with JAR (v1) + v2 + v3. Modern Android only needs v2+, but OEM
  installers/security scanners (ColorOS/realme UI) are happiest with all three.
- `versionCode = 2000 + build number` (2017 for 1.7.0) so it upgrades over 1.6.0
  (2016), 1.5.1 (2015), 1.5.0 (2014), 1.4.2 (2013), 1.4.1 (2012), 1.4.0 (2011), 1.3.2 (2010), 1.3.1 (2009), 1.3.0 (2008), 1.2.2 (2007), 1.2.1 (2006), 1.2.0 (2005), 1.1.2
  (2004), 1.1.1 (2003) and the old
  split-per-abi 1.1.0 packages (2002 arm64 / 1002 armv7).
- Android rendering uses Skia (`io.flutter.embedding.android.EnableImpeller=false`):
  Impeller's software renderer on the API 30 test emulator dropped draw calls
  (for example the Servers page header); Skia renders every screen reliably.
- `-Xmx2g` Gradle heap and `kotlin.incremental=false` in `android/gradle.properties`
  (the latter avoids Kotlin incremental-cache-close failures on this toolchain/FS).

Android behaviour:

- Background operation: connecting starts a foreground `VpnService` with a persistent
  RU/EN notification ("VPN активен", Disconnect action). On first launch the app asks
  (RU/EN) to disable battery optimization (`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`),
  remembers that it asked, and Settings → "Фоновая работа VPN" shows the state and
  reopens the system dialog or the battery-optimization list.
- Background reliability: the Home screen shows a warning banner with
  «Настроить» while battery optimization or notifications are not allowed, and a
  setup dialog lists live statuses with buttons for battery exemption,
  notification settings, the app-info page and a **vendor-neutral** guide:
  Xiaomi/Redmi/Poco (MIUI/HyperOS), Samsung One UI, realme/OPPO/OnePlus and
  other Android. On Android 13+
  notification permission is required to connect (denying it opens the
  notification settings and explains why). The service is declared
  `stopWithTask="false"` and `onTaskRemoved` keeps it alive when the app is
  swiped from recents.
- 1.2.0 native helper tries the MIUI, ColorOS/OxygenOS, vivo and Huawei/Honor
  auto-start screens and falls back to the system app-info page (Samsung One
  UI). The generic buttons are «Настройки приложения» and «Фоновая активность
  и автозапуск (разрешение системы)». There is **no** boot receiver: launching
  at power-on is not an app feature (the OEM "auto-start" switch is only the
  background-activity permission).
- **Always-on VPN** (1.2.0): the system can start `MaVpnService` on its own at
  boot / on network changes (`android.net.VpnService` action +
  `SUPPORTS_ALWAYS_ON`). With no UI attached, the service launches a headless
  Flutter engine (`backgroundMain`) that reads `portable_data` from the native
  files dir, brings up the core and the tunnel, and stays until disconnect.
  Opening the app adopts that running core (the headless engine is dropped and
  the UI keeps the tunnel); notification Disconnect or a system stop tears the
  headless session down cleanly. Kill-switch (“Block connections without VPN”)
  is not implemented. Settings → «Always-on VPN» shows the `always_on_vpn_app`
  state and opens the system VPN settings, where the user enables Always-on for
  MA Proxy. With Always-on on, a disconnect made in the app can be undone by
  the system on the next boot/network change; turn Always-on off in VPN
  settings to stay disconnected.
- If the activity/Flutter engine is recreated while the foreground service kept
  the tunnel up, the new engine re-attaches to the running core over its stored
  gRPC port instead of stopping the VPN. If the OS kills the whole process, the
  "user wants connected" flag persists in native prefs and the app reconnects
  automatically when reopened; an explicit disconnect (in-app, notification
  button, system revoke) clears that flag.
- VPN consent: the in-app start waits up to 180 s for the system consent dialog
  (the Dart channel waits 200 s), so reading the dialog calmly does not fail the
  connect. A plain `stopService()` cannot end a `VpnService` while the TUN fd is
  open, so disconnect explicitly closes the TUN, drops the notification and stops
  the service; otherwise the tunnel would stay up after the UI says "disconnected".
- Per-app: Settings → Applications lists installed apps (`QUERY_ALL_PACKAGES`) and
  stores package names; only the chosen apps enter the TUN (`addAllowedApplication`),
  everything else connects directly. Windows keeps its exe-path/process-matching
  allowlist.
- Russian domains direct / all through proxy: Hiddify `region: 'ru'` vs `'other'` on
  Android (no route-rule/process/find-process is sent); DNS presets work as on Windows.
- Subscriptions, nodes, auto-best, manual selection, manual ping, live traffic
  (2-second snapshots, idle time excluded), hourly auto-update interval, RU/EN,
  themes, the new wordmark (MA gradient + dark/white Proxy), full labels and the
  compact quick actions work as on Windows.
- Auto-update is visible in 1.2.0: Settings shows «Каждый час · обновлено
  06:23», and the auto-update dialog shows the last subscription update, the
  last check this session, any error, and «Проверить сейчас» (forces a refresh
  even when the interval is off).
- Hourly auto-update runs while the app process is alive (kept alive by the foreground
  VPN service while connected); if the process was not running, the startup check
  catches up stale subscriptions when the app is opened next.
- Windows-only features are hidden or absent on Android: autostart at boot (hidden in
  Settings), tray/window management, system kill switch, tile/shortcut and
  "open data folder". VPN consent is requested whenever `VpnService.prepare` requires it.
- If Android kills the app process the tunnel drops (the service is
  `START_NOT_STICKY`), but reopening the app auto-reconnects (see above); a stale
  service without a reachable core is cleaned up first.

Data (`getApplicationSupportDirectory()/portable_data`, app-private):
`profiles.json`, `settings.json`, `core/` — same layout as Windows.

Verification of 1.2.0 (historical; current checks are in `docs/DEVELOPMENT.md`):
`flutter analyze` and `flutter test`; release APK packaging/signature
(v1+v2+v3)/zipalign 16 KB/merged manifest checks; and an Android 11 (API 30) x86_64
emulator run of the same Dart/Kotlin code: launch, final UI, profile import,
VPN consent (including a 32-second wait), TUN + proxy IP 89.22.232.52, traffic,
ping, per-app picker, battery-optimization prompt + system allow, background
warning banner + setup dialog, 35 s background with screen off, process kill →
auto-reconnect on reopen, activity recreation → adopt running tunnel without
restarting the core, notification "Отключить", in-app disconnect cleanup and no
auto-reconnect after an explicit disconnect, About 1.2.0, full labels and the
new wordmark, manual «Проверить сейчас» (updatedAt 06:23 → 07:02 with the proxy
connected), and **Always-on VPN**: system starts the headless session
(`backgroundMain`), TUN comes up without UI, opening the UI adopts it (same
process, no new core, WebView shows 89.22.232.52), and notification Disconnect
tears the headless session down cleanly. On Windows the 1.2.0 exe was launched
from a copy of the live data: window 440×804, startup auto-update refreshed the
copy's URL subscription (updatedAt 06:23 → 07:13, final build 06:23 → 07:44). Live UI visuals were checked
through the widget previews in `screenshots/ui4/` (desktop capture returns a
white D3D surface for Flutter windows in this session).
The ARM64 APK could not run on the x86_64 emulator (expected NO_MATCHING_ABIS),
so the real-phone check — and in particular the OEM install flow and
Xiaomi/Samsung/realme "background activity / auto-start" permissions — is still
required; see `RELEASE-ANDROID-1.2.0.md`.

## Data

- `portable_data/profiles.json` — subscriptions and parsed server data.
- `portable_data/settings.json` — DNS, domain routing, theme, language,
  autostart, auto-select, subscription auto-update interval and per-app
  choices.
- `portable_data/core/` — Hiddify-core state, cached rule sets and logs.
- `portable_data/app.lock`, `instance.port` — single-instance support.

## License

MA Proxy is licensed under GPL-3.0-or-later. See `LICENSE.md` and
`THIRD_PARTY_NOTICES.md`. The Hiddify name and logo are not used for this
application and no endorsement by the Hiddify authors is implied. The
"Поток" logo and brandbook live in the repository's `logos/` and `brandbook/`
folders; the app uses the files from `assets/branding/`.

# Third-party notices

MA Proxy is a thin client for Windows and Android built on Hiddify-core.

## Hiddify-core 6.1.0

The `MAProxyCore.exe`, `hiddify-core.dll` and `libcronet.dll` files in this
folder come from Hiddify-core 6.1.0:

- https://github.com/hiddify/hiddify-core
- https://github.com/hiddify/hiddify-core/releases/tag/v6.1.0
- License: GNU GPL v3 or later (the distribution also carries the upstream
  name/branding clause of Hiddify-core / hiddify-sing-box).

`MAProxyCore.exe` is the Hiddify-core engine executable renamed and with its
Windows version resource and icon replaced (description "MA Proxy Core
Engine", product "MA Proxy", MA Proxy icon); the engine code itself is
unmodified. The corresponding Hiddify-core source is available at the
Hiddify-core tag above; it is not vendored in this repository. When
distributing binaries, provide the corresponding source or a written offer
as required by GPL. The engine's GPL v3 licence applies.

### Android library (`hiddify-core.aar`)

The Android build bundles `android/app/libs/hiddify-core.aar` (215,971,757
bytes, extracted unmodified from `hiddify-lib-android.tar.gz` of the Hiddify-core
6.1.0 release: `https://github.com/hiddify/hiddify-core/releases/download/v6.1.0/hiddify-lib-android.tar.gz`).
It is the gomobile binding of Hiddify-core / libbox (`go.libbox.gojni`,
`com.hiddify.core.libbox.*`, `com.hiddify.core.mobile.*`) and contains the Go
engine as `libhiddify-core.so` for arm64-v8a, armeabi-v7a, x86 and x86_64.

- License: GNU GPL v3 or later, with the same upstream additional
  permissions/restrictions (Section 7 terms: forks must be published
  open-source, the upstream name/design may not be reused on stores, credit
  and licence link required). See `hiddify-core` `LICENSE.md` in the source
  repository.
- The Android bridge (`android/app/src/main/kotlin/com/maproxy/app/*.kt`),
  the Dart bridge (`lib/android/**`) and `android/**` are MA Proxy's own
  code, written against the published gomobile API; no Hiddify application
  Kotlin or Dart source was copied.
- The Android app is labelled "MA Proxy", uses package `com.maproxy.app` and
  MA Proxy's own icon/branding; no Hiddify name, logo or launcher label is
  used, and no endorsement by the Hiddify authors is implied.
- MA Proxy is distributed under GPL-3.0-or-later as well; the corresponding
  source of this application is in this repository, and the unmodified
  Hiddify-core sources are available at the upstream tag above (not vendored
  here).

Hiddify-core wraps hiddify-sing-box, a fork of sing-box:

- https://github.com/hiddify/hiddify-sing-box
- License: GNU GPL v3 or later, plus the upstream name/branding clause.

The gRPC/protobuf stubs under `lib/hiddify/generated` are generated from the
Hiddify-core `.proto` files and are covered by the same license. The generated
files were copied from the Hiddify app repository for compatibility with the
6.1.0 core.

Hiddify app (reference for the generated stubs and the core API):

- https://github.com/hiddify/hiddify-app
- License: GNU GPL v3.

## Flutter and Dart packages

Flutter's own license notices are bundled in `data/flutter_assets/NOTICES.Z`
(Windows, in the app's data folder) and in the Android APK's
`assets/flutter_assets/NOTICES.Z`. The Dart package licenses are listed there
as well.

Notable desktop packages: `window_manager` (MIT), `tray_manager` (MIT, built
on `nativeapi`), `file_selector` (BSD-3-Clause), `grpc` / `protobuf`
(BSD-3-Clause), `path`, `ffi`, `path_provider`. On Android the app additionally
uses `path_provider` (`path_provider_android`) and `file_selector`
(`file_selector_android`), both BSD-3-Clause; the desktop window/tray plugins
are not invoked on Android.

## Brand identity

The "Поток" logo, wordmark and palette used by the interface and the
application icon are original artwork for MA Proxy (see `logos/` and
`brandbook/` in the source repository): gradient `#2F7BFF → #3EDCFF →
#9B7BFF`, dark tile `#1B2F76 → #0B1544 → #05091D`. System fonts
(Bahnschrift and Segoe UI) are used at runtime and are not redistributed.

## MA Proxy

MA Proxy is free software, licensed under the GNU GPL v3 or later. If you
distribute a build, publish the corresponding source of this application as
well. The upstream Hiddify names and logos are not used as the name of this
application and no endorsement by the Hiddify authors is implied.

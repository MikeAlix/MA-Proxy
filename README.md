# MA Proxy — рабочее пространство проекта

MA Proxy — VPN-клиент для Windows и Android (Flutter UI + Hiddify-core 6.1.0). Версия **1.2.0**:
Windows `1.2.0+5`, Android `versionCode 2005`.

Описание и архитектура — в [`thin_vpn/README.md`](./thin_vpn/README.md), состав релиза и контрольные
суммы — в [`dist/RELEASE-1.2.0.md`](./dist/RELEASE-1.2.0.md) и
[`dist/RELEASE-ANDROID-1.2.0.md`](./dist/RELEASE-ANDROID-1.2.0.md).

## Структура

| Путь | Что это |
|---|---|
| `thin_vpn/` | Исходники Flutter-приложения (Windows + Android): `lib/`, `assets/`, `android/`, `windows/`, `core/win64/`, `test/`, `pubspec.*`. |
| `scripts/` | Скрипты окружения и сборки: `dev-env.ps1`, `build-windows.ps1`, `build-android.ps1`, `build-all.ps1`, `install-android.bat`. |
| `dist/` | Готовые сборки 1.2.0: Windows portable ZIP, Android APK, `install-android.bat`, release-notes и `SHA256SUMS.txt`. Бинарники исключены из Git, release-notes и контрольные суммы версионируются. |
| `brandbook/` | Мини-брендбук: PDF, страницы, исходники сборки (`_build/`), ассеты. |
| `logos/` | Логотипы и иконки (выбранный вариант «Поток» / `variant-3-flow` и исторические варианты). |
| `screenshots/` | Макеты и снимки: `ui4/` (Windows), `android/` (Android), `android_ui/` (Android-макеты). |
| `android_research/` | Исторические технические материалы Android-интеграции (`REPORT.md`, `ANDROID_IMPLEMENTATION.md` для 1.1.0). |

Внешние клоны `hiddify-app-src` / `hiddify-core-src` и старые материалы VPN-сервера в репозиторий не
входят; ссылки на upstream и лицензии — в [`thin_vpn/THIRD_PARTY_NOTICES.md`](./thin_vpn/THIRD_PARTY_NOTICES.md)
и [`thin_vpn/LICENSE.md`](./thin_vpn/LICENSE.md).

## Среда разработки на этой машине

- **Flutter 3.50.3 / Dart 3.14.3**: `D:\tools\flutter`; `flutter` добавлен в пользовательский `PATH`.
- **Windows**: Visual Studio Build Tools 2026 с workload «Desktop development with C++», MSVC и
  Windows SDK 10.0.26100; `flutter doctor` — без замечаний.
- **Android**: Temurin JDK 21 `D:\tools\android-jdk21`; Android SDK `D:\tools\android-sdk`
  (platform 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358, CMake 3.22.1);
  `GRADLE_USER_HOME=D:\tools\android-gradle-home`. Flutter настроен на этот JDK
  (`flutter config --jdk-dir=D:\tools\android-jdk21`).
- Пользовательские переменные окружения `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`,
  `GRADLE_USER_HOME` и `PATH` настроены; для текущего терминала также работает
  `. .\scripts\dev-env.ps1`.
- **Android-подпись**: `thin_vpn/android/key.properties` → `thin_vpn/android/app/maproxy-release.jks`
  (alias `maproxy`). Сертификат прежний, SHA-256
  `A7:EC:05:6C:5A:2A:5F:AE:97:D6:30:F8:60:F3:17:8C:1F:A7:5C:E3:12:B3:A0:14:B5:F5:F3:81:31:58:BC:5F`;
  пароли перевыпущены 20.12.2026. `key.properties` и `*.jks` исключены из Git — не коммитить и не
  пересоздавать ключ без плана сохранения обновлений.
- **Hiddify-core**: `thin_vpn/core/win64/` (`hiddify-core.dll`, `libcronet.dll`, `MAProxyCore.exe`) и
  `thin_vpn/android/app/libs/hiddify-core.aar` — обязательные бинарные зависимости.

## Быстрый старт

```powershell
. .\scripts\dev-env.ps1
cd thin_vpn
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
cd ..

# Сборка + упаковка в dist\
.\scripts\build-windows.ps1
.\scripts\build-android.ps1

# Всё сразу: pub get, analyze, test, Windows, Android
.\scripts\build-all.ps1
```

Если PowerShell блокирует локальные скрипты, запускать так:
`powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-all.ps1`.

- `build-windows.ps1` собирает release и упаковывает `dist\MA-Proxy-portable-win64.zip`
  (корень `MA Proxy/`, без `portable_data`, с README/LICENSE/NOTICES).
- `build-android.ps1` собирает `arm64` (несжатые native-libs) и `universal` (arm64 + armeabi-v7a,
  сжатые native-libs), подписывает через `key.properties` (v1+v2+v3), проверяет `apksigner` и
  `zipalign -P 16` и кладёт APK в `dist\`. Параметр `-Arm64Only` оставляет только основной APK.

## Проверки и заметки

- **20.12.2026, текущий прогон**: `flutter analyze --no-fatal-infos --no-fatal-warnings` — 0 ошибок и
  предупреждений, 45 info-замечаний; `flutter test` — 6/6. Windows `MAProxy.exe` имеет версию
  `1.2.0+5`; portable ZIP распакован и запущен в tray-режиме, создан `portable_data`. Android APK
  проверены по подписи и упаковке; подробности — в release-notes.
- **Не проверялось в этот прогон**: запуск Android APK на реальном ARM64-телефоне/эмуляторе и
  VPN-подключение. Перед публикацией нужен тест на устройстве, особенно OEM-разрешения фоновой
  работы и Always-on VPN.
- В `dist/` бинарники (ZIP/APK) исключены из Git как генерируемые артефакты; release-notes,
  `SHA256SUMS.txt` и `install-android.bat` версионируются. `build/`, `.dart_tool/`,
  `android/.gradle/`, `windows/flutter/ephemeral/` — кэши и пересоздаются автоматически.
- **Известный долг по брендбуку**: PDF v1.0 описывает базовый «Поток» и классический lockup, а в
  UI 1.2.0 используется новый градиентный wordmark (`thin_vpn/assets/branding/wordmark-new-*.png`)
  без SVG-исходника. Это зафиксировано в `brandbook/README.md` и `logos/README.md`; обновление
  брендбука — следующий шаг.
- Исходники Hiddify-core в репозиторий не входят (только бинарники). При распространении сборок
  необходимо соблюсти GPL: предоставить соответствующий исходный код upstream или письменное
  предложение; см. `thin_vpn/THIRD_PARTY_NOTICES.md`.
- `thin_vpn/README.md` — основной технический README (архитектура, Android-особенности, Always-on,
  ограничения).

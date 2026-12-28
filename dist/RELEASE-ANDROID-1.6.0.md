# MA Proxy 1.6.0 — Android

Дата сборки: 28.12.2026.

## Изменения

- Слой абстракции ядра `CoreBackend`: `AppController` и UI не импортируют типы Hiddify;
  Hiddify-адаптеры в `lib/core/hiddify/`. `auto_select_policy.dart` работает с нейтральными
  `CoreAutoGroup`/`CoreGroupItem`.
- Android-граница: `MaVpnService` принимает `MaTunnelConfig`/`MaRoute`; `MaProxyPlugin` не
  импортирует Hiddify и использует `MaCoreHost`/`MaCoreRuntime`; Hiddify-lifecycle в
  `HiddifyCoreHost`.
- Hiddify-core 6.2.1 **собран из исходников** (`make android`, upstream commit `bb574df`):
  `hiddify-core.aar` 206 514 741 байт, SHA-256
  `6d4a1d59325159fb873afb34215cee68508b906922b24bee713e11559cd5556e`.
  Набор классов `com.hiddify.core.*` и ABI совпадают с релизным AAR.
- `versionName 1.6.0`, `versionCode 2016`; `minSdk 24`, `targetSdk 36`; прежний сертификат;
  подпись v1+v2+v3 и `zipalign -P 16` подтверждены.

## Файлы

| Файл | ABI | Размер | SHA-256 |
|---|---|---:|---|
| `MA-Proxy-android-1.6.0-arm64.apk` | `arm64-v8a` | 58 524 125 байт | `7F47A5A2D3DC9356B89EC95753D323A2F1627ACB16830AA6A4E53AFF784BD609` |
| `MA-Proxy-android-1.6.0-arm64-uncompressed.apk` | `arm64-v8a` | 158 081 501 байт | `9C68FD97A324B82CF9D880A8815A48FEA7F333234FEBD5155FD4EC675C8458CF` |
| `MA-Proxy-android-1.6.0-universal.apk` | `arm64-v8a`, `armeabi-v7a` | 113 836 887 байт | `10EB74A57550E112DB77D4F0905A5C990BE18007C2D06C30B627AC369B510755` |

Основной файл — компактный `arm64.apk` (сжатые native-библиотеки, распаковка при установке).

## Проверка

- `flutter analyze`: 0 ошибок/предупреждений, 53 info; `flutter test`: 24/24.
- Внутри arm64 APK — исходно собранная `libhiddifycore.so` (после штатного
  `llvm-strip --strip-unneeded` при упаковке AGP; содержит строки версии `v6.2.1`,
  `1.15.0-alpha.13`, ревизии `bb574df`).
- APK в этом прогоне **не устанавливался на телефон**: предыдущая версия 1.5.x проверялась
  пользователем, а 1.6.0 отличается слоем абстракции и пересобранным ядром. Требуется
  проверка установки, подключения, переключения узлов и Always-on VPN на устройстве.

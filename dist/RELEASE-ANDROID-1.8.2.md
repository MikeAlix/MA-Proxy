# MA Proxy 1.8.2 — Android

Дата сборки: 29.12.2026.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.2-arm64.apk` (основной компактный) | 58 606 045 байт | `DE91E15F5859AED3042A11698D846418F3035925DAA44C00AC26A4954F44246F` |
| `MA-Proxy-android-1.8.2-arm64-uncompressed.apk` | 158 278 109 байт | `6423FD8381E29090590AE4D2D700E457F1355C1DD5F9E9BCC2F7377CD30387EB` |
| `MA-Proxy-android-1.8.2-universal.apk` | 114 000 727 байт | `4A7F569D8C32E3F23C22AA754959568732BD76D99C3DFD353465998E038E6472` |

`versionName 1.8.2`, `versionCode 2021`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

Главное изменение: Doze pause/wake Hiddify-core (`ACTION_DEVICE_IDLE_MODE_CHANGED`).
На реальном Android-устройстве это исправление ещё не проверялось.

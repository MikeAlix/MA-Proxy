# MA Proxy 1.8.11 — Android

Дата сборки: 31.12.2026.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.11-arm64.apk` (основной компактный) | 58 638 813 байт | `5D109CF40EBC8573B8D27874C735119008B1CAF7B5634E084C8F4C85A0D8BBDD` |
| `MA-Proxy-android-1.8.11-arm64-uncompressed.apk` | 158 343 645 байт | `54674BF8C9B48C47E5CF71C6CED9676A1A76A0401081FBD1C4C7B425140E73F5` |
| `MA-Proxy-android-1.8.11-universal.apk` | 114 070 359 байт | `FB7E18F9DD45D3C3DBD14D6C9C3FA4F42C223D0628E03B4526B35111572343FB` |

`versionName 1.8.11`, `versionCode 2036`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

На сотовой сети TCP-узлы (включая SSH) имеют приоритет над UDP; UDP остаётся
fallback, если рабочих TCP-узлов нет.

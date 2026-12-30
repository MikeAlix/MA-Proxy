# MA Proxy 1.8.4 — Android

Дата сборки: 30.12.2026.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.4-arm64.apk` (основной компактный) | 58 618 333 байта | `5357EC0C9EDA9BDB66F9867A31E9B394357849559F8471BC964B6C78C48374E2` |
| `MA-Proxy-android-1.8.4-arm64-uncompressed.apk` | 158 278 109 байт | `E0759867B5026AFDE65EB31CC5BA6D8FDA174443E58BC7EA10A0C92C337B68E1` |
| `MA-Proxy-android-1.8.4-universal.apk` | 114 025 303 байта | `D672D9B33278B5A1ADF72489A91A0F47E3AA29CA57E094B50766BE24C11A42F7` |

`versionName 1.8.4`, `versionCode 2027`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

Главное изменение: «Только выбранные приложения» теперь реализованы через exclude-список,
чтобы не ломать DNS приложений вне VPN. На реальном устройстве исправление ещё не
проверялось.

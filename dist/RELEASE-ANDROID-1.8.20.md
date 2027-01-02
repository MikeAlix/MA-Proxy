# MA Proxy 1.8.20 — Android

Дата сборки: 02.01.2027.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.20-arm64.apk` (основной компактный) | 58 552 797 байт | `4AA50DB431F693EA14B140E110FF1790202617B952E9DB6E71C7B9ED3DDBC0E6` |
| `MA-Proxy-android-1.8.20-arm64-uncompressed.apk` | 158 081 501 байт | `A66C109F8B77D186F4D40E9F21B738865E4A483E9DF5C1E5D3A5EA3C5BDC5C9F` |
| `MA-Proxy-android-1.8.20-universal.apk` | 113 898 327 байт | `504C2741E8FD8BFCBF6F7376A5130FE1F3647D625FA76B7DB1C35DE3AC3E62AC` |

`versionName 1.8.20`, `versionCode 2045`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

TLS-фрагментация и дополнительные TLS-параметры убраны; адрес проверки перенесён
в основной блок «Сеть». Android 10+ скачивает обновление в публичную Downloads.

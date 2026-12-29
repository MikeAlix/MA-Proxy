# MA Proxy 1.8.0 — Android

Дата сборки: 29.12.2026.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.0-arm64.apk` (основной компактный) | 58 606 045 байт | `90363CB8C92BE2995B6DA38B91C8C4EFD5763A620361BA8F13E2B39003B186E5` |
| `MA-Proxy-android-1.8.0-arm64-uncompressed.apk` | 158 278 109 байт | `DA00A7257B819367CA06CF4F3E5907ECE3395CCD446459BBCD28DCDBF3B348B6` |
| `MA-Proxy-android-1.8.0-universal.apk` | 114 000 727 байт | `543B858F70A2E33B19BAB06E10BBC549501D7B663239FBAE1FF6B4E33A38CB26` |

`versionName 1.8.0`, `versionCode 2018`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

Изменения те же, что в Windows-сборке: удалены WARP, Xray-флаг, DNS-туннели и
нерабочий TLS padding; оставлены реально применяемые TLS-параметры.

Установка через ADB: `install-android.bat` из релиза. APK не устанавливался на
реальное устройство в этом прогоне.

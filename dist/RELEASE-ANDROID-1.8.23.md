# MA Proxy 1.8.23 — Android

Дата сборки: 02.01.2027.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-android-1.8.23-arm64.apk` (основной компактный) | 58 556 893 байт | `14EE33D7E60C67CE02A0948A8A229BC255F1C418B1204E74AA146BA77A1057B0` |
| `MA-Proxy-android-1.8.23-arm64-uncompressed.apk` | 158 081 501 байт | `12FC6A40EE5C3E4BEB8741C681CEFD16E269B50D0BE74F610E4B460DA724A0A0` |
| `MA-Proxy-android-1.8.23-universal.apk` | 113 898 327 байт | `4AFA2D277FF2D9DF74C0313EE0A599F23E6D3C493CA9CA8AEEE6103E75A7F29B` |

`versionName 1.8.23`, `versionCode 2048`. Подписи JAR v1 и APK Signature Scheme v2/v3
проверены, `zipalign -P 16` подтверждён.

Автопереподключение на уровне приложения: контроль ядра и выбранного узла,
повторные попытки каждые 10 с до восстановления связи, пауза без сети,
`START_STICKY` у VPN-сервиса, автозапуск после перезагрузки/обновления
приложения (`BootReceiver`) без Android Always-on VPN. Android 10+ скачивает
обновление в публичную папку Downloads.

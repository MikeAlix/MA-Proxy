# MA Proxy 1.7.0 — Android

Дата сборки: 28.12.2026.

## Изменения

- **WARP-цепочка**: `unblocker` (после VPN) и `extra_security` (перед VPN); WARP Auto,
  WireGuard, AmneziaWG, MASQUE. Бесплатный WARP без аккаунта.
- **Xray-совместимый разбор** (`use-xray-core-when-possible`).
- **Расширенные TLS-параметры**: fragment size/sleep, mixed-case SNI, padding, spoof SNI
  (метод + TTL).
- Подписи DNSTT, MasterDNS, Soar, AmneziaWG, WARP, MASQUE, GooseRelay, Psiphon, Sudoku;
  транспортные подписи VLESS · XHTTP/mKCP/XDRIVE.
- Подготовка DNS-туннелей: скрытые helper-узлы не показываются, видимый backend получает
  подпись DNSTT, ручной аварийный выбор в настройках; автовыбор не выбирает DNS-туннели,
  пока есть рабочие обычные узлы.
- `versionName 1.7.0`, `versionCode 2017`; `minSdk 24`, `targetSdk 36`; прежний сертификат;
  v1+v2+v3 и `zipalign -P 16` подтверждены.

## Файлы

| Файл | ABI | Размер | SHA-256 |
|---|---|---:|---|
| `MA-Proxy-android-1.7.0-arm64.apk` | `arm64-v8a` | 58 618 333 байта | `A4A360E83F4289991BB307134FB7B873DD3C3E8E3AAC92DE77053B5ECED8C29E` |
| `MA-Proxy-android-1.7.0-arm64-uncompressed.apk` | `arm64-v8a` | 158 282 205 байт | `113CF6935C9956CC0722F12BC1909881ED9E7B2E9AC79EB9C9A3004C8E73CB76` |
| `MA-Proxy-android-1.7.0-universal.apk` | `arm64-v8a`, `armeabi-v7a` | 114 025 303 байта | `EF129944F47B62A24FD305C099FBC8ECD4E756F43A8478823FC15FE19B032B1E` |

Основной файл — компактный `arm64.apk`.

## Проверка и ограничения

- `flutter test`: 29/29; `flutter analyze`: 0 ошибок/предупреждений, 53 info.
- `scripts/verify-core-link-import.ps1`: XHTTP, mKCP, XDRIVE, DNSTT и MasterDNS ссылки
  разобраны ядром 6.2.1.
- APK не устанавливался на реальное Android-устройство в этом прогоне; WARP и расширенные
  TLS-трюки требуют проверки на живой сети. Серверная часть DNS-туннелей не входит в релиз.

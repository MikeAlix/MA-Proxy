# MA Proxy 1.8.0 — Windows portable

Дата сборки: 29.12.2026.

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-portable-win64.zip` | 62 874 235 байт | `0877B00DB1948C058A6B5B869E8363DA43D16DDAD3554F8082D6C4CF277B6F16` |

Версия приложения: `1.8.0+18`. Ядро: Hiddify-core **6.2.1** (собрано из исходников).

## Изменения

- удалены WARP-цепочка, Xray-совместимый флаг и поддержка DNS-туннелей;
- удалены нерабочие TLS padding-параметры;
- оставлены fragment size/sleep + mixed-case SNI и spoof SNI/method/TTL с их
  реальными ограничениями по протоколам;
- Mieru-outbound Hiddify-core не передаёт `mtu`/`traffic-pattern`; для UDP-транспорта
  Mieru используй `mtu: 1400` на сервере;
- `flutter analyze`: 0 ошибок/предупреждений, 52 info; `flutter test`: 28/28.

Подробности — в `docs/releases/v1.8.0.md` и `docs/DEVELOPMENT.md`.

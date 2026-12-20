# MA Proxy 1.2.0 — Windows portable

Дата сборки: 20.12.2026.

## Файл

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-portable-win64.zip` | 61 448 820 байт | `167856883C959B34A5B0E4D6DFCAC2081AAA650BCCA5FEC8C4BD6B80E80F7327` |

Версия приложения: `1.2.0+5` (проверена по версии PE-файла `MAProxy.exe`).
Внутри ZIP корневая папка `MA Proxy/`, без `portable_data`, с `README.md`, `LICENSE.md` и
`THIRD_PARTY_NOTICES.md`.

## Состав

- `MAProxy.exe` — Flutter Windows runner, `1.2.0+5`;
- `data/` — AOT-снимок и ассеты Flutter;
- `MAProxyCore.exe` — Hiddify-core 6.1.0 (ресурсы/иконка MA Proxy);
- `hiddify-core.dll`, `libcronet.dll` — движок и его зависимость;
- DLL Flutter и плагинов, документация и лицензии.

## Установка

1. Распаковать архив в обычную локальную папку (например, `D:\Programs\VPN\MA Proxy`).
2. Запустить `MAProxy.exe`. Манифест запрашивает права администратора — это нужно для TUN и
   автозапуска.
3. Данные и подписки создаются рядом в `portable_data/`; папку можно переносить целиком.

## Что проверено

- Flutter 3.50.3 / Dart 3.14.3; Visual Studio Build Tools 2026 (C++), Windows SDK 10.0.26100.
- `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 ошибок и предупреждений, 45 info.
- `flutter test`: 6/6.
- Release-сборка Windows и упаковка ZIP; у ZIP проверены пути с `/`, наличие документации и
  отсутствие `portable_data`.
- ZIP распакован во временную папку, `MAProxy.exe` запущен в tray-режиме (`--autostart`,
  `MA_PROXY_NO_AUTOSTART=1`), процесс остался жив, создан `portable_data/` (`core`, `app.lock`,
  `instance.port`), затем процесс остановлен.

## Ограничения

- Бинарники не подписаны Authenticode: при первом запуске Windows SmartScreen может показать
  предупреждение. Для публичного распространения нужен сертификат подписи кода.
- В этом прогоне не проверялось реальное VPN-подключение и TUN-маршрутизация; проверены сборка,
  запуск и создание данных приложения.
- Исходники Hiddify-core не входят в репозиторий; см. `THIRD_PARTY_NOTICES.md`.

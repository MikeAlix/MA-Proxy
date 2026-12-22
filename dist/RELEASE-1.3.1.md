# MA Proxy 1.3.1 — Windows portable

Дата сборки: 23.12.2026.

## Файл

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-portable-win64.zip` | 61 465 002 байт | `12EE71F53023044CF9DCFF9C37DEB3631AD7438D6DF6B28861F65DED0223CEB1` |

Версия приложения: `1.3.1+9`.

## Что исправлено

- В «Автозагрузке» Windows вместо `MA Proxy.cmd` создаётся ярлык `MA Proxy.lnk` с иконкой
  `MAProxy.exe`. Цель ярлыка — задача `MA Proxy Autostart` (`schtasks.exe /Run`), поэтому запуск
  остаётся привилегированным и без UAC.
- При обновлении старый `MA Proxy.cmd` и его запись StartupApproved удаляются автоматически.
- При отключении автозагрузки удаляются и новый, и legacy-ярлык.

## Проверено

- `WindowsAutostart.apply(true, ...)` создал ярлык; свойства проверены: target
  `C:\Windows\System32\schtasks.exe`, arguments `/Run /TN "MA Proxy Autostart"`, icon
  `...\MAProxy.exe,0`, WindowStyle 7.
- Иконка, извлечённая из `.lnk`, — фирменная иконка MA Proxy.
- `flutter analyze`: 0 ошибок и предупреждений, 45 info; `flutter test`: 18/18.

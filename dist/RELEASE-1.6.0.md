# MA Proxy 1.6.0 — Windows portable

Дата сборки: 28.12.2026.

## Файл

| Файл | Размер | SHA-256 |
|---|---:|---|
| `MA-Proxy-portable-win64.zip` | 62 816 155 байт | `90774F4B29B455095BFD27F2E05279C678987B9CB37E8C6D449B71EABD93CC6D` |

Версия приложения: `1.6.0+16`. Ядро: Hiddify-core **6.2.1**, собрано из исходников upstream.

## Изменения

- Добавлен слой абстракции ядра `CoreBackend`: UI и `AppController` работают только с
  нейтральными моделями MA Proxy; Hiddify перенесён в `lib/core/hiddify/`.
- Windows `hiddify-core.dll` и лаунчер `MAProxyCore.exe` собраны из исходников Hiddify-core
  v6.2.1 (`make windows-amd64`, commit `bb574df`); `MAProxyCore.exe` отбрендирован
  (иконка/версия 6.2.1.0/описания MA Proxy). `libcronet.dll` — прежняя upstream-зависимость.
- Проверено: `MAProxyCore.exe version` → `hiddify-core version v6.2.1`, ревизия
  `bb574df75ae6f703420e1748657eecc2e9fff9ce`; `core --mode 3 --listen 127.0.0.1:0`
  выдаёт `HIDDIFY_CORE_LISTEN`/`HIDDIFY_CORE_READY` и корректно завершается по stdin.
- `flutter analyze`: 0 ошибок/предупреждений, 51 info; `flutter test`: 24/24.
- Полный сеанс подключения на этой Windows-сборке отдельно не прогонялся: во время сборки
  была активна установленная копия 1.5.0. Перезапустите приложение из новой папки, чтобы
  использовать 1.6.0.

Инструкция по самостоятельной сборке ядра и хеши — `docs/HIDDIFY_CORE_BUILD.md`.

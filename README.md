<p align="center">
  <img src="docs/assets/hero.png" alt="MA Proxy — VPN-клиент для Windows и Android" width="100%">
</p>

<p align="center">
  <a href="https://github.com/MikeAlix/MA-Proxy/releases/latest"><img src="https://img.shields.io/github/v/release/MikeAlix/MA-Proxy?style=for-the-badge&label=release&color=2F7BFF" alt="Последний релиз"></a>
  <img src="https://img.shields.io/badge/Windows-10%2B-2F7BFF?style=for-the-badge&logo=windows&logoColor=white" alt="Windows 10+">
  <img src="https://img.shields.io/badge/Android-7.0%2B-3EDCFF?style=for-the-badge&logo=android&logoColor=white" alt="Android 7.0+">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MikeAlix/MA-Proxy?style=for-the-badge&color=9B7BFF" alt="GPL-3.0"></a>
</p>

<h3 align="center">Простой VPN-клиент для Windows и Android</h3>
<p align="center">Flutter UI · Hiddify-core 6.2.1 · открытый исходный код</p>

## О проекте

**MA Proxy** — лёгкий кроссплатформенный VPN-клиент с единым интерфейсом для Windows и Android.
Подписки импортируются из буфера обмена, файла или по URL; несколько подписок объединяются в один
список серверов. Под капотом — [Hiddify-core 6.2.1](https://github.com/hiddify/hiddify-core) и
маршрутизация трафика через TUN.

> **Приватность. Скорость. Простота.**

## Возможности

- Импорт и хранение нескольких подписок; ручное и автоматическое обновление по URL.
- Качественный автовыбор всегда включён и считает средний балл скорости и пинга (равные веса,
  нормализация по лучшему узлу): немного более быстрый протокол с вдвое большим пингом больше не
  выигрывает. Неизмеренные узлы не отсекаются из-за одного раннего результата, а скоростной раунд
  ждёт URL-пинг всех доступных узлов. После удачной проверки подписки автовыбор заново проверяет
  узлы и переключается на лучший. Ручной выбор сервера выключает автовыбор и сохраняется после
  перезапуска. На мобильной сети
  UDP-протоколы допускаются к выбору только после подтверждённой скоростной пробы.
- Мобильный профиль Android: URL-проверка каждые 60 секунд, приоритет TCP/TLS на сотовой сети,
  немедленная перепроверка при смене сети и адаптивный интервал скоростных проб.
- Российский адрес проверки доступности (настраиваемый), расширенные TLS-параметры (размер и
  задержка фрагментации, padding, spoof SNI с выбором метода и TTL), компактная диагностика и
  повтор обновления подписки с backoff при сбое.
- **WARP-цепочка** без аккаунта и сервера: режимы «После VPN — обход блокировок» (рекомендуется
  для bridge-маршрута с сохранением RU-direct на route-01) и «Перед VPN — скрыть IP»; транспорт
  WARP Auto, WireGuard, AmneziaWG или MASQUE.
- Xray-совместимый разбор ссылок (флаг `use-xray-core-when-possible`); импорт XHTTP, mKCP и
  XDRIVE проверен через парсер ядра. Подписи новых протоколов: DNSTT, MasterDNS, Soar,
  AmneziaWG, WARP, GooseRelay, Psiphon и др.
- Подготовка к DNS-туннелям: DNSTT/MasterDNS/Soar распознаются и доступны для ручного
  аварийного выбора, но не участвуют в обычном автовыборе, пока есть рабочие обычные узлы.
  Серверная часть DNS-туннеля в установщик пока не входит.
- TUN-маршрутизация, российские домены напрямую или весь трафик через прокси.
- Выбор DNS, allowlist приложений, интерфейс на русском и английском языках.
- Автоподключение после входа в Windows при включённой автозагрузке и наличии активных серверов.
- Светлая и тёмная темы, фирменная айдентика «Поток» с обновлённым wordmark: увеличенное `roxy`
  на базовой линии P и подпись `MAX ANONIM PROXY` до края большого `x`.

| Windows | Android |
|---|---|
| Portable-сборка, данные рядом с `MAProxy.exe` | `VpnService` с foreground-уведомлением |
| Автозапуск с автоподключением, системный трей, восстановление после сна | Always-on VPN и headless-сессия |
| Повышение прав для TUN, одиночный экземпляр | Разрешения фоновой работы и автозапуска OEM |
| Интеграция с системным списком приложений | Allowlist по package name |

## Скачать

Готовые сборки публикуются в разделе **[Releases](https://github.com/MikeAlix/MA-Proxy/releases/latest)**.

| Платформа | Файл | Описание |
|---|---|---|
| Windows 10+ | `MA-Proxy-portable-win64.zip` | Portable-сборка: распаковать и запустить `MAProxy.exe` |
| Android 7.0+ | `MA-Proxy-android-<версия>-arm64.apk` | Основной APK для `arm64-v8a`, библиотеки без сжатия |
| Android 7.0+ | `MA-Proxy-android-<версия>-universal.apk` | Запасной APK для `arm64-v8a` + `armeabi-v7a` |

В каждом релизе также лежат `SHA256SUMS.txt` и `install-android.bat` для установки через ADB.
APK подписываются стабильным сертификатом MA Proxy; обновления ставятся поверх предыдущих версий.

## Скриншоты

<table>
<tr>
<td align="center"><img src="screenshots/ui4/home_440_light.png" width="360" alt="MA Proxy для Windows"><br><sub>Windows · главный экран</sub></td>
<td align="center"><img src="screenshots/android/android_home_connected.png" width="280" alt="MA Proxy для Android"><br><sub>Android · подключено</sub></td>
</tr>
</table>

Больше экранов — в [`screenshots/`](screenshots/), фирменные материалы — в [`brandbook/`](brandbook/) и
[`logos/`](logos/).

## Технологии

- **UI:** Flutter 3.50.3 / Dart 3.14.3, Material-компоненты, локализация RU/EN.
- **Windows:** нативный runner на C++, работа с треем, автозапуском и правами администратора.
- **Android:** Kotlin-хост, `MaVpnService`, `VpnService.Builder`, foreground/Always-on VPN.
- **Ядро:** Hiddify-core 6.2.1, локальный gRPC, сгенерированные protobuf-клиенты. Ядро подключено через собственный интерфейс `CoreBackend`; Hiddify изолирован в адаптерах `lib/core/hiddify/` и Android `HiddifyCoreHost`/`MaPlatform`, поэтому приложение можно переключать на другое ядро без изменения UI и автовыбора ([архитектура](docs/CORE_ABSTRACTION.md)).

## Сборка из исходников

Для клонирования нужен [Git LFS](https://git-lfs.com/): два крупных бинарника ядра хранятся через LFS,
а APK/ZIP — только в GitHub Releases.

```powershell
git lfs install
git clone https://github.com/MikeAlix/MA-Proxy.git
cd MA-Proxy

. .\scripts\dev-env.ps1
.\scripts\build-all.ps1
```

`build-all.ps1` выполняет `flutter pub get`, анализ, тесты и собирает Windows + Android.
Отдельные сборки: `.\scripts\build-windows.ps1` и `.\scripts\build-android.ps1`.
Требования к toolchain и особенности локальной машины описаны в
[`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md).

## Структура репозитория

| Путь | Назначение |
|---|---|
| `thin_vpn/` | Flutter-приложение: `lib/`, `android/`, `windows/`, `assets/`, `test/` |
| `thin_vpn/core/win64/` | Windows-бинарники Hiddify-core (крупный DLL — через Git LFS) |
| `thin_vpn/android/app/libs/` | Android AAR Hiddify-core (через Git LFS) |
| `thin_vpn/lib/core/` | Контракт `CoreBackend`, фабрика и адаптеры ядра; Hiddify-детали в `core/hiddify/` |
| `scripts/` | Окружение, сборка, контрольные суммы и публикация релизов |
| `docs/` | Разработка, релизный процесс, материалы для GitHub Releases и hero-баннер |
| `brandbook/`, `logos/` | Мини-брендбук, логотипы, палитра и правила айдентики |
| `screenshots/` | Актуальные снимки Windows и Android |
| `dist/` | Локальные артефакты сборки; бинарники в Git не попадают |
| `android_research/` | Исторические технические материалы Android-интеграции |

## Версии и релизы

Каждая версия получает тег `vX.Y.Z` и GitHub Release с Windows portable, Android APK, контрольными
суммами и release notes. Исходники и release notes версионируются, а готовые бинарники — нет.
Пошаговый процесс для следующих версий: [`docs/RELEASING.md`](docs/RELEASING.md).

## Безопасность

- Ключи подписи, `key.properties`, пароли и токены не хранятся в репозитории.
- Android-сборки подписываются стабильным ключом; сертификат:
  `SHA-256 A7:EC:05:6C:5A:2A:5F:AE:97:D6:30:F8:60:F3:17:8C:1F:A7:5C:E3:12:B3:A0:14:B5:F5:F3:81:31:58:BC:5F`.
- О проблемах безопасности и утечках — через приватный reporting в GitHub; подробности в
  [`SECURITY.md`](SECURITY.md).

## Лицензия

Проект распространяется под **GNU GPL v3 или более поздней версии**. Полный текст — в [`LICENSE`](LICENSE).
Hiddify-core и его зависимости распространяются под GPL v3; сведения об upstream-источниках и
лицензиях — в [`thin_vpn/THIRD_PARTY_NOTICES.md`](thin_vpn/THIRD_PARTY_NOTICES.md). Исходники
Hiddify-core в этот репозиторий не входят: при распространении бинарников необходимо соблюсти
требования GPL к предоставлению соответствующего исходного кода.

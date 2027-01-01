# Разработка MA Proxy

Технические детали приложения и архитектуры — в [`../thin_vpn/README.md`](../thin_vpn/README.md).
Этот документ описывает окружение, сборку и проверку на текущей машине разработки.

## Окружение на этой машине

- **Flutter 3.50.3 / Dart 3.14.3** — `D:\tools\flutter`; `flutter` добавлен в пользовательский `PATH`.
- **Visual Studio Build Tools 2026** — workload «Desktop development with C++», MSVC и Windows SDK
  10.0.26100; `flutter doctor` проходит без замечаний.
- **Android:** Temurin JDK 21 — `D:\tools\android-jdk21`; Android SDK — `D:\tools\android-sdk`
  (platform 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358, CMake 3.22.1);
  `GRADLE_USER_HOME=D:\tools\android-gradle-home`.
- Flutter привязан к JDK 21: `flutter config --jdk-dir=D:\tools\android-jdk21`.
- Пользовательские переменные окружения `JAVA_HOME`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`,
  `GRADLE_USER_HOME`, `MA_PROXY_FLUTTER` и `PATH` настроены.

Для нового терминала:

```powershell
. .\scripts\dev-env.ps1
```

Скрипт выставляет переменные для текущего сеанса. Если PowerShell блокирует локальный скрипт,
запускайте оболочку с `-ExecutionPolicy Bypass`.

## Быстрый старт

```powershell
. .\scripts\dev-env.ps1
cd thin_vpn
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
```

Полная сборка из корня репозитория:

```powershell
.\scripts\build-windows.ps1   # сборка + dist\MA-Proxy-portable-win64.zip
.\scripts\build-android.ps1   # arm64 + universal APK, подпись и проверки
.\scripts\build-all.ps1       # pub get, analyze, test и обе сборки
```

- `build-windows.ps1` копирует `build\windows\x64\runner\Release\*` без `portable_data` в корень
  `MA Proxy/` и добавляет README/LICENSE/NOTICES. ZIP содержит пути с `/`.
- `build-android.ps1` собирает `arm64` (несжатые native-libs) и `universal` (arm64 + armeabi-v7a,
  сжатые native-libs), затем переподписывает APK через `apksigner` (v1+v2+v3) и проверяет
  `zipalign -P 16`. Параметр `-Arm64Only` оставляет только основной APK.
- `build-all.ps1` в конце обновляет `dist/SHA256SUMS.txt`.

## Git LFS

Два файла Hiddify-core превышают лимит GitHub в 100 МБ на файл и хранятся через Git LFS:

- `thin_vpn/android/app/libs/hiddify-core.aar` — около 216 МБ;
- `thin_vpn/core/win64/hiddify-core.dll` — около 135 МБ.

После клонирования проверьте, что LFS-объекты скачаны:

```powershell
git lfs install
git lfs pull
git lfs ls-files
```

APK и Windows portable ZIP в Git не коммитятся: они публикуются в GitHub Releases. При обновлении
ядра меняйте файлы по тем же путям — правила `.gitattributes` продолжат хранить их в LFS.

## Android-подпись

- `thin_vpn/android/key.properties` → `thin_vpn/android/app/maproxy-release.jks`, alias `maproxy`.
- Сертификат: `CN=MA Proxy, OU=Android, O=MA Proxy, L=Moscow, C=RU`,
  SHA-256 `A7:EC:05:6C:5A:2A:5F:AE:97:D6:30:F8:60:F3:17:8C:1F:A7:5C:E3:12:B3:A0:14:B5:F5:F3:81:31:58:BC:5F`.
- Пароли перевыпущены 20.12.2026; сертификат и ключ не менялись. `key.properties`, `*.jks` и
  резервные копии ключа не коммитятся и не прикладываются к релизам.
- Для нового канала публикации (Google Play) используйте Play App Signing; не заменяйте ключ без
  плана сохранения обновлений уже установленных APK.

## Проверки текущей версии 1.8.15

- DNS по умолчанию: Google DNS `tcp://8.8.8.8` (Cloudflare DoH на некоторых
  российских сетях недоступен). Старый дефолт Cloudflare без отметки явного
  выбора один раз мигрирует на Google; явный выбор Cloudflare сохраняется.
- Нижнее меню/рейл: убран `PageController`-анимация, которая могла расходиться
  с активной кнопкой при быстрых переключениях. Теперь один `_index` управляет
  и `IndexedStack`, и подсветкой вкладки — переключение мгновенное и всегда
  согласованное.
- `flutter test`: 46/46; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.15+40`; Android `versionCode 2040`.

## Проверки версии 1.8.14

- SSH-ветка: если обычные узлы прошли URL-тест, но скорость по ним ещё/вообще
  не измерена, SSH больше не удерживается — выбирается обычный узел. SSH
  возвращается только при недоступности обычных узлов или после измеренно
  медленной скорости.
- Свежесть скорости: для каждого результата хранится время; на сотовой сети
  данные старше 10 минут, на Wi-Fi/Windows — 30 минут считаются устаревшими.
  Устаревшие скорости не используются для выбора SSH и не показываются в
  диагностике.
- Диагностика: «Проверить сейчас» и открытие диалога сразу показывают
  «Проверяю…», запускают download-пробы без ожидания 10 с URL-теста и 30 с
  сбора задержек; для узлов без задержки используется текущий узел. Прогресс
  снимается через 15 с, время последней проверки обновляется сразу.
- `flutter test`: 46/46; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.14+39`; Android `versionCode 2039`.

## Проверки версии 1.8.13

- Private-обновление на Android теперь скачивается через системный
  `DownloadManager`, а не открывается в браузере. Это обходит проблему сервера,
  который отдаёт APK с `Content-Type: text/plain` (браузер показывает код).
  `DownloadManager` сохраняет файл под именем из URL, ставит MIME APK и показывает
  системное уведомление о загрузке; после завершения пользователь открывает его
  и устанавливает APK. При ошибке DownloadManager — fallback на браузер.
- `flutter test`: 45/45; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.13+38`; Android `versionCode 2038`.

## Проверки версии 1.8.12

- URL-тест: приложение больше не задаёт `connection-test-urls` одним адресом;
  Hiddify-core сам добавляет fallback-адреса (Apple captive, Cloudflare, Google).
  Пользовательский `connection-test-url` остаётся первым в списке.
- Дефолт проверки доступности сменён с `https://ya.ru/robots.txt` на
  `https://www.google.com/generate_204`; старый дефолт мигрирует один раз,
  явно выбранный пользователем адрес сохраняется (`russianTestUrlExplicit`).
- `flutter test`: 45/45; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.12+37`; Android `versionCode 2037`.

## Проверки версии 1.8.11

- Сотовая сеть: если есть хотя бы один рабочий TCP-узел (SSH тоже TCP), UDP-узлы
  в автовыборе не участвуют. UDP остаётся fallback только когда ни один TCP-узел
  не прошёл URL-тест; в этом случае разрешены и ещё не измеренные UDP-узлы.
- К UDP-only добавлен `awg`; Mieru UDP отличается от Mieru TCP по transport/имени
  (`-udp`/`-tcp`), поэтому на сотовой сети Mieru TCP выбирается, а Mieru UDP
  откладывается как fallback.
- `flutter test`: 44/44; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.11+36`; Android `versionCode 2036`.

## Проверки версии 1.8.10

- Private-обновления: манифест `https://ma.web-zapravka.ru/hbs83w83f9fdow8fhjwof/ma_proxy/apk/latest.json`
  (`version`, `build`, `android.url`, `android.sha256`, при наличии `windows`).
  Private-сборка сравнивает версию и build, показывает «Доступна версия X Private»
  и кнопку «Скачать обновление», открывающую APK-ссылку. Если манифест
  недоступен/невалиден — fallback на прежнее уведомление по публичному GitHub.
  Public-сборка по-прежнему проверяет GitHub Releases.
- `scripts/make-private-manifest.ps1` генерирует `dist/latest.json` при private-сборке
  из версии/build pubspec и SHA-256 private-артефактов; public-сборка его пропускает.
  Для private 1.8.10 манифест также сохраняется в папке сборки.
- Private-ветка: встроенная подписка переведена на новый URL
  `https://ma.web-zapravka.ru/hbs83w83f9fdow8fhjwof/ma_proxy/keys/ma-proxy.txt`
  (старый `/proxy_keys/ma-proxy.txt` отдаёт 403).
- `flutter test`: 43/43; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.10+35`; Android `versionCode 2035`.

## Проверки версии 1.8.9

- Диагностика: скорость снова измеряется и в ручном режиме. Открытие
  «Диагностики» и кнопка «Проверить сейчас» запускают URL-тест и скоростную
  пробу; в строке режима теперь показывается «Ручной выбор», если автовыбор
  выключен.
- Ротация протоколов: «Настройки → Ротация протоколов» — выключена / каждые
  12 часов / каждые 24 часа (по умолчанию 12 ч). В auto-режиме раз в интервал
  выбирается лучший узел следующего доступного обычного протокола; SSH в
  ротацию не входит и остаётся резервом. Выбранный протокол удерживается
  (фильтр `preferredTags`), при его недоступности auto-best возвращается к
  обычному пулу. Ручной выбор не затрагивается.
- Watchdog: при включённом автовыборе раз в ~60 с URL-тестируется текущий узел;
  если он не отвечает, запускается URL-тест всех узлов и auto-best переключает
  соединение на рабочий.
- `flutter test`: 42/42; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.9+34`; Android `versionCode 2034`.

## Проверки версии 1.8.8

- DNS: у пресетов в диалоге появились краткие описания (шифрование, фильтрация,
  совместимость); по умолчанию выбран Cloudflare DoH
  (`https://1.1.1.1/dns-query`). Старые настройки с сохранённым прежним
  дефолтом `google` без отметки явного выбора мигрируют на Cloudflare один раз;
  явный выбор Google сохраняется (`dnsPresetExplicit`).
- При недоступности Cloudflare Hiddify-core автоматически использует
  DNS-группу: транспортные варианты выбранного адреса, затем Google, RethinkDNS
  и Cloudflare DoH через профиль — отдельный «следующий провайдер» встроен в ядро.
- Android: раз в сутки (при запуске/возврате в приложение и по таймеру) проверяются
  отключение оптимизации батареи и разрешение уведомлений. Если что-то не настроено
  и уведомления разрешены — показывается системное уведомление «Проверка фоновой
  работы» с перечнем проблем; если уведомления запрещены, остаётся баннер на главной.
- `flutter test`: 39/39; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.8+33`; Android `versionCode 2033`.

## Проверки версии 1.8.7

- Автовыбор: SSH переведён в резервный протокол. Если есть рабочий не-SSH узел,
  SSH не участвует в конкуренции; при измеренной скорости обычных узлов ниже
  512 КиБ/с (~4 Мбит/с) и скорости SSH минимум в 1.5 раза выше выбирается
  самый быстрый измеренный SSH. Если обычных рабочих узлов нет — SSH доступен
  как fallback. Пока скорость обычных узлов не измерена, они не считаются
  медленными. Уже выбранный SSH удерживается, пока обычные узлы остаются
  медленными, и возвращает управление после восстановления их скорости.
  Ручной выбор SSH не ограничен.
- `flutter test`: 38/38 (добавлены 8 тестов SSH-политики);
  `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.7+32`; Android `versionCode 2032`.

## Проверки версии 1.8.6

- Главная: у кнопки темы убрано масштабирование при наведении/нажатии
  (`hoverScale`/`pressScale` = 1.0), остался только цветовой отклик.
- Нижнее меню: переключение вкладок ускорено с 340 до 180 мс (`easeOut`),
  у кнопок убран press-scale, фон выбранной кнопки анимируется 140 мс,
  иконка меняется простым fade 120 мс без `easeOutBack`/scale.
- Private: в «О программе» добавлен отдельный бейдж `PRIVATE-СБОРКА` в дополнение
  к строке `Версия 1.8.6 Private`.
- `flutter test`: 30/30; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.6+31`; Android `versionCode 2031`.

## Проверки версии 1.8.5

- Проверка обновлений через GitHub Releases API (`releases/latest`): раз в неделю
  в фоне после запуска и вручную кнопкой «Проверить обновления» в настройках.
  Сравниваются версии `tag_name` и `kAppVersion`; при наличии новой версии на
  главной показывается баннер, в настройках — статус и кнопка «Открыть релиз».
  Private-сборка использует ту же проверку, но показывает уведомление
  «Вышла публичная версия X. Private-сборку обновите самостоятельно».
- Для private-сборок добавлены отдельные название `MA Proxy Private`,
  applicationId `com.maproxy.app.private`, имена APK/ZIP с `Private` и подпись
  версии в настройках. Public и private имеют одинаковые версию и build number.
- `flutter test`: 30/30 (добавлены тесты разбора релиза и сравнения версий);
  `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.5+30`; Android `versionCode 2030`.

## Проверки версии 1.8.4

- Android per-app «Только выбранные приложения»: режим include переведён с
  `addAllowedApplication()` на инвертированный exclude-список
  (`addDisallowedApplication()` для всех установленных приложений, кроме выбранных,
  с учётом общих UID и обязательным исключением самого MA Proxy). Причина: allow-list
  в Android глобально подменяет системный DNS на VPN-сервер, и приложения вне списка
  теряют разрешение имён. Exclude-путь сохраняет физический DNS для остальных приложений,
  а MA Proxy остаётся вне TUN.
- Подписка: старый URL `.../in-route.txt` теперь отвечает HTTP 403; приватная сборка
  удаляет профиль с этим URL при запуске, активная подписка — `.../ma-proxy.txt`.
- `flutter test`: 28/28; `flutter analyze`: 0 ошибок/предупреждений, 52 info.
- Версия: `1.8.4+27` (публичная); Android `versionCode 2027`.

## Проверки версии 1.8.3

- Главная: убран дублирующий префикс `Max Anonim Proxy` в строке под логотипом (остался
  `Простой клиент для Windows/Android`); кнопки «Добавить подписку» и «Подписки» стали
  крупнее и занимают всю ширину строки; у переключателя темы добавлена подпись «Тема».
- Нижнее меню: «Серверы» → «Подписки».
- Экран подписок: удалены фильтры протоколов с количеством; кнопки «Подписки» и
  «Добавить подписку» получили подписи и вынесены под заголовок; серверы сгруппированы
  по подпискам (заголовок подписки + её серверы), а не общим плоским списком.
- Настройки: «Фоновая работа VPN» → «Фоновая работа приложения»; Always-on-блок больше
  не советует выключать Always-on без контекста — заметка показывается по состоянию
  (включён/выключен) и объясняет штатное поведение Android. Мобильный профиль,
  TLS-фрагментация, адрес проверки и дополнительные TLS-параметры объединены в
  диалог «Дополнительные настройки». Диагностика перенесена сразу под «Автопроверка
  подписок».
- По умолчанию: `mobileProfile = true`, `tlsFragment = true` (явно сохранённый `false`
  у пользователя остаётся `false`).
- Российская маршрутизация: `ru-direct` теперь включает суффиксы `.ru`, `.рф`, `.su`,
  `.xn--p1ai` (кириллица и punycode); правило добавлено и в обычный режим, и в
  per-app-правила Windows.
- `flutter test`: 28/28; `flutter analyze`: 0 ошибок/предупреждений, 52 info.

## Проверки версии 1.8.2

- Android: добавлен Doze-обработчик по образцу Hiddify — `MaVpnService` слушает
  `PowerManager.ACTION_DEVICE_IDLE_MODE_CHANGED`; при входе в Doze вызывает
  `MaCoreRuntime.host.pause()` → `HiddifyCore.pause()`, при выходе —
  `wake()`. Это закрывает idle-соединения перед сном и сбрасывает устаревшие
  сокеты после пробуждения. Без этого ping/health-check мог проходить, а страницы
  не открывались до истечения старых TCP-соединений.

- Исправлена строка в «Настройки → О программе»: версия теперь `1.8.1` (раньше была
  захардкожена `1.7.0` независимо от версии сборки).

- Удалены WARP-цепочка и все её настройки: `warpChainEnabled`, `warpChainRole`, `warpMode`,
  `effectiveChainStatus`, `chain-status`, `unblocker`/`extra-security`; UI и диалог WARP удалены.
  WARP-логика остаётся в ядре, но MA Proxy её больше не запрашивает.
- Удалён Xray-совместимый флаг `xrayCoreWhenPossible` / `use-xray-core-when-possible` и его UI.
- Удалена поддержка DNS-туннелей: нет UI-селектора, `dnsTunnelNodes`, специальных подписей
  DNSTT/MasterDNS/Soar и исключения из автовыбора. При разборе конфигурации DNS-tunnel
  транспорты и их detour-backend скрываются из списка узлов.
- TLS: оставлены только параметры, которые Hiddify-core реально применяет:
  `tlsFragmentSize`, `tlsFragmentSleep`, `tlsMixedSniCase` (TLS WebSocket/gRPC/HTTPUpgrade/
  XHTTP/HTTP), `tlsSpoofEnabled`, `tlsSpoofSni`, `tlsSpoofMethod`, `tlsSpoofTtl`
  (TLS-over-TCP, кроме REALITY/QUIC, не сочетается с фрагментацией). `tlsPadding`,
  `tlsPaddingSize`, `enable-padding` и `padding-size` удалены: ветка padding в ядре отключена.
- `flutter test`: 28/28 (добавлены регрессии на отсутствие WARP/Xray/padding в JSON и
  скрытие DNS-tunnel узлов/backend-ов); `flutter analyze --no-fatal-infos --no-fatal-warnings`:
  0 ошибок/предупреждений, 52 info.
- Версия: `1.8.2+21`; Android versionCode = `2000 + 21 = 2021`.
- Границы: APK/Windows-сборка 1.8.2 пересобраны; Doze-исправление на реальном устройстве
  не проверялось — нужен тест пользователя.

## Проверки версии 1.6.0

- Добавлен слой абстракции ядра: `lib/core/core_contract.dart` (`CoreBackend` и нейтральные
  модели), `lib/core/core_factory.dart`; Hiddify перенесён в `lib/core/hiddify/`
  (`HiddifyDesktopCore`, `HiddifyAndroidCore`, `hiddify_models.dart`, `hiddify_config.dart`,
  `hiddify_settings.dart`). Подробности — `docs/CORE_ABSTRACTION.md`.
- `AppController` принимает `CoreBackend` через конструктор (`coreBackend`), в обычном
  запуске выбирает реализацию фабрика. UI и `auto_select_policy.dart` больше не импортируют
  protobuf Hiddify; `AppSettings` вынесены в `lib/settings.dart`.
- Android: `MaVpnService` принимает нейтральный `MaTunnelConfig`/`MaRoute`; `MaProxyPlugin`
  работает через `MaCoreHost`/`MaCoreRuntime`, Hiddify-lifecycle вынесен в `HiddifyCoreHost`.
  Kotlin-модуль `:app:compileReleaseKotlin` проходит.
- **Hiddify-core 6.2.1 собран из исходников** (Windows `make windows-amd64`, Android
  `make android`, upstream commit `bb574df`): `hiddify-core.dll`, `MAProxyCore.exe` (из
  `HiddifyCore.exe` с брендингом MA Proxy), `hiddify-core.aar`. `libcronet.dll` — заранее
  собранная upstream зависимость, совпадает с релизной по SHA-256. Тулчейн и команды —
  `docs/HIDDIFY_CORE_BUILD.md`.
- Проверено: собранный `MAProxyCore.exe version` → `hiddify-core version v6.2.1`,
  ревизия `bb574df…`; запуск `core --base-dir … --mode 3 --listen 127.0.0.1:0` печатает
  `HIDDIFY_CORE_LISTEN`/`HIDDIFY_CORE_READY` и корректно завершается по закрытию stdin.
  В arm64 APK лежит исходно собранная `libhiddifycore.so` (после штатного
  `llvm-strip --strip-unneeded` при упаковке AGP; строки версии и ревизии присутствуют).
- `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 ошибок/предупреждений, 51 info;
  `flutter test`: 24/24 (20 прежних + 4 теста абстракции/маппинга).
- Windows: PE `1.6.0+16`; Android: `versionName 1.6.0`, `versionCode 2016`, `minSdk 24`,
  `targetSdk 36`; подпись прежним сертификатом; v2/v3 подтверждены, JAR v1 для API 21–23;
  `zipalign -P 16` успешен. Основной Android APK — компактный arm64 (58,5 МБ).
- Границы: Android APK в этом прогоне не устанавливался на реальное устройство; полный
  сеанс подключения на Windows-сборке 1.6.0 отдельно не прогонялся (в системе была активна
  установленная копия 1.5.0). Проверены сборка, запуск ядра и протокол готовности.

## Проверки версии 1.5.1

- Код приложения относительно 1.5.0 не менялся; изменены упаковка Android и номер версии.
- **Компактный arm64 APK стал основной сборкой** (`useLegacyPackaging=true`: native-библиотеки
  сжаты, `extractNativeLibs=true`, распаковка при установке, около 58 МБ). Дополнительно
  собираются `arm64-uncompressed` (около 158 МБ, без распаковки) и `universal` (ARM64 + ARMv7).
- Windows: PE `1.5.1+15`; Android: `versionName 1.5.1`, `versionCode 2015`, `minSdk 24`,
  `targetSdk 36`; прежний сертификат; v2/v3 подтверждены, JAR v1 проверена для API 21–23;
  `zipalign -P 16` успешен.
- `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 ошибок/предупреждений, 45 info;
  `flutter test`: 20/20.
- Пользователь подтвердил установку и работу на телефоне обеих сборок 1.5.0 — обычной
  (несжатой) и компактной; поэтому компактная выбрана основной.

## Проверки версии 1.5.0

- `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 ошибок и предупреждений, 45 info-замечаний.
- `flutter test`: 20/20; добавлены тесты нейтрального приоритета для неизмеренного узла с низким
  пингом, сбалансированного качества (среднее нормализованных скорости и пинга), принудительного
  переключения после проверки подписки, мобильного фильтра UDP-узлов, российского URL проверки и
  TLS-фрагментации.
- Hiddify-core обновлён **6.1.0 → 6.2.1** (Windows DLL/engine и Android AAR), protobuf-заглушки
  пересобраны из `.proto` 6.2.1, grpc/protobuf обновлены до 5.2.1/6.1.0. Android-бридж переведён
  на новые Kotlin/gomobile-биндинги `com.hiddify.core.*`. `MAProxyCore.exe version` подтверждает
  `v6.2.1`; `--help` и загрузка библиотеки проверены.
- Windows: версия PE `1.5.0+14`; в Android-карточке Always-on VPN убрана зависимая от OEM строка
  статуса, оставлены описание и кнопка системных настроек. Исправлен экспорт композитного lockup (roxy больше не
  масштабируется повторно, полная `y` и подпись не обрезаются). Манифест `asInvoker`, ручной запуск
  сам запрашивает повышение через
  ShellExecute `runas`, автозагрузочный экземпляр без прав передаёт запуск задаче планировщика.
  Проверено: `MAProxy.exe --autostart` без прав завершился за 430 мс с кодом 0, задача
  `MA Proxy Autostart` обновила Last Run Time, UAC не появился. После обновления установленной копии
  запущен один экземпляр, задача и `MA Proxy.lnk` указывают на установленный `MAProxy.exe`.
- Автозапуск Windows: `MA Proxy.lnk` создан через `WindowsAutostart.apply` и проверен (цель
  `MAProxy.exe`, аргументы `--autostart`, `IconLocation=MAProxy.exe,0`); старый `MA Proxy.cmd`
  и его запись StartupApproved удалены. Иконка, извлечённая из ярлыка, — фирменная иконка MA Proxy.
- Android: `versionCode 2014`, `minSdk 24`, `targetSdk 36`; сертификат прежний; v2/v3 подтверждены,
  JAR v1 проверена для диапазона API 21–23; `zipalign -P 16` успешен.
- Проверка на реальном Android-устройстве с живой подпиской остаётся за пользователем: нужно
  подтвердить качественный выбор сервера, мобильный профиль, смену сети и обновление подписки.
- Запуск Android APK на реальном ARM64-телефоне/эмуляторе в этот прогон не выполнялся; перед
  публикацией нужен тест установки, VPN consent, TUN, фоновой работы и OEM-разрешений.

## Известные ограничения

- **Windows Authenticode:** сертификата подписи кода в проекте нет; SmartScreen может предупреждать.
- **Исходники Hiddify-core:** в репозиторий не входят, только бинарники. Для распространения сборок
  нужно предоставить соответствующий upstream-исходник или письменное предложение по GPL.
- **Брендбук:** PDF v1.0 описывает классический lockup, тогда как UI 1.2.x использует новый
  градиентный wordmark (`thin_vpn/assets/branding/wordmark-new-*.png`) без SVG-исходника. Это
  зафиксировано в `brandbook/README.md` и `logos/README.md`.
- **Android-тесты:** устройство/эмулятор не подключены; сведения о более ранних проверках на
  эмуляторе см. в `thin_vpn/README.md`.

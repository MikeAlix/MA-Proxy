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

## Проверки текущей версии 1.7.0

- **WARP-цепочка:** в `AppSettings` добавлены `warpChainEnabled`, `warpChainRole`
  (`unblocker`/`extra_security`), `warpMode` (`warp_auto`/`warp`/`warp_awg`/`warp_masque`);
  `buildHiddifySettingsJson` передаёт `chain-status` и объект `unblocker`/`extra-security`
  с `mode`. В настройках — переключатель, выбор роли и транспорта в диалоге. Для bridge
  рекомендуется `unblocker` (RU-direct на route-01 сохраняется); `extra_security` скрывает
  адреса от route-01. Живое подключение WARP в этом прогоне не проверялось.
- **Xray-совместимый разбор:** добавлен `xrayCoreWhenPossible` → `use-xray-core-when-possible`.
  В Hiddify-core 6.2.1 флаг пробрасывается в `ray2sing`, но Xray-ветка там отключена
  (`if false && ...`); XHTTP/mKCP/XDRIVE разбираются нативными парсерами. Проверено
  `scripts/verify-core-link-import.ps1`: все три ссылки и DNS-туннельные `dnst://` дают
  ожидаемые outbound-ы (`vless` с transport `xhttp`/`mkcp`/`xdrive`, `dnstt`+`socks`,
  `masterdns`). Скрипт можно запускать повторно.
- **Расширенные TLS-параметры:** `tlsFragmentSize`, `tlsFragmentSleep`, `tlsMixedSniCase`,
  `tlsPadding`, `tlsPaddingSize`, `tlsSpoofEnabled`, `tlsSpoofSni`, `tlsSpoofMethod`,
  `tlsSpoofTtl`; JSON `tls-tricks` с `enable-fragment`, `fragment-size`, `fragment-sleep`,
  `mixed-sni-case`, `enable-padding`, `padding-size`, `spoof-sni`, `spoof-method`,
  `spoof-ttl`. Диапазоны нормализуются/валидируются (`normalizeRange`), TTL 1..255.
  По умолчанию блок `tls-tricks` не отправляется, как и раньше.
- **Подписи протоколов:** DNSTT, MasterDNS, Soar, AmneziaWG, WARP, MASQUE, GooseRelay,
  Psiphon, Sudoku; для VLESS/VMess/Trojan показывается транспорт (XHTTP, mKCP, XDRIVE,
  WebSocket, gRPC и т.д.).
- **Подготовка DNS-туннелей:** скрытые helper-узлы с `§hide§` исключаются из списка
  выбираемых узлов; видимый SOCKS/SSH backend с detour на DNSTT получает тип DNSTT.
  DNS-туннели исключаются из обычного автовыбора, пока есть обычные узлы с валидным
  URL-тестом; если таких нет — становятся fallback. В настройках есть информационный
  диалог и ручной выбор аварийного DNS-туннеля. Серверная часть не реализовывалась.
- `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 ошибок/предупреждений, 53 info;
  `flutter test`: 29/29 (добавлены тесты WARP JSON/round-trip, Xray-флага, расширенных TLS,
  подписей/транспортов, DNS-туннельных helper-ов).
- Windows: PE `1.7.0+17`; Android: `versionName 1.7.0`, `versionCode 2017`, `minSdk 24`,
  `targetSdk 36`; подпись прежним сертификатом; v2/v3 подтверждены, JAR v1 для API 21–23;
  `zipalign -P 16` успешен. Основной Android APK — компактный arm64.
- Границы: Android APK не устанавливался на реальное устройство в этом прогоне; WARP-цепочка
  и расширенные TLS-трюки не проверялись живым подключением (нужна сеть/подписка).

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

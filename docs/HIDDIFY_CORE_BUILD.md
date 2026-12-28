# Сборка Hiddify-core 6.2.1 из исходников

В MA Proxy 1.6.0 Windows- и Android-библиотеки Hiddify-core собраны из исходного кода
upstream, а не взяты из готового релиза. Это первый шаг к собственной сборке и контролю
версии; исходники upstream при этом не патчились.

## Источник

| Параметр | Значение |
|---|---|
| Репозиторий | https://github.com/hiddify/hiddify-core |
| Тег / версия | `v6.2.1` |
| Коммит | `bb574df75ae6f703420e1748657eecc2e9fff9ce` (`release: version 6.2.1`) |
| Субмодуль | `hiddify-sing-box` — версия, закреплённая в `v6.2.1` (`1.15.0-alpha.13`) |
| Лицензия | GNU GPL v3 или новее (см. `LICENSE.md` upstream и `thin_vpn/THIRD_PARTY_NOTICES.md`) |

Локальная копия исходников: `D:\tools\core-build\src\hiddify-core`.
Тулчейны и результаты: `D:\tools\core-build\`.

## Тулчейн

| Инструмент | Версия/путь |
|---|---|
| Go | 1.27.3 `windows/amd64` (требование `go.mod`) |
| MinGW-w64 GCC | 16.2.0 (winlibs, `x86_64-w64-mingw32-gcc`, UCRT POSIX SEH) |
| GNU make | `D:\tools\core-build\toolchains\make\bin\make.exe` |
| Kotlin | 2.4.10 (`kotlinc-jvm`, JRE 21) |
| Android NDK | 28.2.13676358 (`D:\tools\android-sdk\ndk\28.2.13676358`) |
| JDK | 21.0.13.1 (`D:\tools\android-jdk21`) |
| Оболочка | Git Bash (MSYS) на Windows 11 x64; WSL не использовался |

Upstream Makefile рассчитан на Linux/macOS: при `OS=Windows_NT` он отказывается работать.
Сборка запускалась из Git Bash с окружением из `D:\tools\core-build\env.sh`:

```bash
# D:\tools\core-build\env.sh (не входит в репозиторий)
export PATH="/d/tools/core-build/toolchains/go/bin:/d/tools/core-build/toolchains/winlibs/mingw64/bin:/d/tools/core-build/toolchains/make/bin:/d/tools/core-build/toolchains/kotlin/kotlinc/bin:/d/tools/android-jdk21/bin:$PATH"
export GOPATH='D:/tools/core-build/gopath'
export GOMODCACHE='D:/tools/core-build/gopath/pkg/mod'
export GOCACHE='D:/tools/core-build/gocache'
export GOENV='D:/tools/core-build/goenv'
export GOTOOLCHAIN=local
export ANDROID_NDK_HOME='D:\tools\android-sdk\ndk\28.2.13676358'
export ANDROID_HOME='D:\tools\android-sdk'
export JAVA_HOME='D:\tools\android-jdk21'
export KOTLIN_HOME='D:\tools\core-build\toolchains\kotlin\kotlinc'
export GIT_TERMINAL_PROMPT=0
unset OS
export MSYS2_ARG_CONV_EXCL='*'
export MSYS_NO_PATHCONV=1
export CODE_VERSION='-X github.com/hiddify/hiddify-core/v2/hcommon/constants.Version=v6.2.1 -X github.com/sagernet/sing-box/constant.Version=1.15.0-alpha.13'
```

`MSYS2_ARG_CONV_EXCL='*'` и `MSYS_NO_PATHCONV=1` нужны, чтобы Git Bash не преобразовывал
POSIX-путь шаблона sparse-checkout `"/lib/windows_amd64/libcronet.dll"` при вызове
native `git.exe`/`go.exe` (иначе `fetch-libcronet` копирует несуществующий путь).

## Windows (`windows-amd64`)

```bash
cd /d/tools/core-build/src/hiddify-core
source /d/tools/core-build/env.sh
make windows-amd64
```

Что делает upstream Makefile: `prepare` → `go-winres` (VERSIONINFO/иконка/манифест) →
`go build -buildmode=c-shared ./platform/desktop` с тегами из `CORE_TAGS`,
`PROTOCOL_TAGS`, `SERVICE_TAGS`, `with_naive_outbound,with_purego` → три C-лаунчера
(`HiddifyCore.exe`, `HiddifyAdmin.exe`, `HiddifyCoreEngine.exe`) → загрузка `libcronet.dll`
из `sagernet/cronet-go` на закреплённом коммите `29b0a1b87e3eef112ebb24164ec096418aeb139b`.

Особенности окружения: MinGW-w64/GCC 16 из winlibs автоматически подмешивает
`default-manifest.o`, что конфликтует с манифестом, который upstream вшивает через
`go-winres`. В локальном тулчейне файл
`winlibs\mingw64\x86_64-w64-mingw32\lib\default-manifest.o` переименован в
`default-manifest.o.disabled` (иначе `ld` падает с `.rsrc merge failure: multiple
non-default manifests`). Это изменение тулчейна, не исходников Hiddify.

Результаты `D:\tools\core-build\out\windows-amd64\`:

| Файл | Размер | SHA-256 |
|---|---:|---|
| `hiddify-core.dll` | 138 231 410 | `b3fcef3f0b3460dfdb01ff5afcce5b44e665d682098e5719c0f8855c0320b4e5` |
| `libcronet.dll` | 9 959 936 | `bcd93db9249e26738c7bbad5ea0f14d0889e4a74d5b1a47bd84f2a524981f6ff` |
| `HiddifyCore.exe` | 76 900 | `bec6ae13015f1188529717268505ebe67a685260ec5310241b843aa04ecd1f38` |
| `HiddifyAdmin.exe` | 69 706 | `262607f6ae29412ea01c80d352086eb780166fee30480c5f5d836d55994a4fe0` |
| `HiddifyCoreEngine.exe` | 77 386 | `d5991c5892547dac20a2e94365f8b2c99383e2f6fea9b2829b838b6d778ed62c` |
| `hiddify-core.h` | 2 726 | `396aea2ec9bd5eb1410a2091fcea9fd8c9b6c94667d04a9ced0600711667b70d` |

`libcronet.dll` совпадает по SHA-256 с файлом из готового релиза v6.2.1 (это заранее
собранная upstream зависимость Cronet, не часть Go-кода Hiddify). Остальные файлы
отличаются от релизных, потому что собраны локально другим компилятором/окружением.

Проверка: `HiddifyCore.exe version` выводит
`hiddify-core version v6.2.1 hiddify-sing-box version 1.15.0-alpha.13` и ревизию
`bb574df…`; `HiddifyCore.exe --help` работает.

## Android (`android`)

```bash
cd /d/tools/core-build/src/hiddify-core
source /d/tools/core-build/env.sh
make android
```

`make android` вызывает `go tool sing-ffi build platform/ffi/ffi.json --platform android`
с тегами из Makefile; для Android требуются NDK и `kotlinc`. Результат —
`D:\tools\core-build\out\android\hiddify-core.aar`, 206 514 741 байт,
SHA-256 `6d4a1d59325159fb873afb34215cee68508b906922b24bee713e11559cd5556e`.

Особенность окружения: `kotlinc.bat` в поставке Kotlin 2.4.10 разбивал
`-J-XX:ActiveProcessorCount=3` по знаку `=` при запуске из MSYS; в локальном тулчейне рядом
добавлен `kotlinc.exe` shim и поправлен bat (jar-файлы компилятора не менялись).

Внутри AAR:

- `AndroidManifest.xml` (пакет `com.hiddify.core`, minSdk 21);
- `classes.jar` (63 719 байт) — те же 32 класса `com.hiddify.core.*`, что и в релизном
  AAR v6.2.1, с той же публичной сигнатурой (проверено `javap`/списком классов);
- `jni/arm64-v8a/libhiddifycore.so`;
- `jni/armeabi-v7a/libhiddifycore.so`;
- `jni/x86/libhiddifycore.so`;
- `jni/x86_64/libhiddifycore.so`.

## Что установлено в MA Proxy 1.6.0

- `thin_vpn/core/win64/hiddify-core.dll` ← `out\windows-amd64\hiddify-core.dll`;
- `thin_vpn/core/win64/libcronet.dll` ← `out\windows-amd64\libcronet.dll`;
- `thin_vpn/core/win64/MAProxyCore.exe` ← `out\windows-amd64\HiddifyCore.exe`, затем
  отбрендирован через `rcedit`: иконка MA Proxy, FileVersion/ProductVersion `6.2.1.0`,
  FileDescription `MA Proxy Core Engine`, ProductName `MA Proxy`,
  OriginalFilename `MAProxyCore.exe`, CompanyName `MA Proxy`;
  SHA-256 итогового файла `4f80187b68e77a3e58ff7b718d1fde5fb94eacd26cc88d9af650cc4bab7d33dc`;
- `thin_vpn/android/app/libs/hiddify-core.aar` ← `out\android\hiddify-core.aar`.

При упаковке APK Android Gradle Plugin применяет к `libhiddifycore.so` штатную
`llvm-strip --strip-unneeded`; поэтому библиотека внутри APK на 16 байт меньше
исходной из AAR (135 078 784 байт, SHA-256
`0c5387a417151b9bab2df2c956d44b21486243f15c91d6c6b64bef27186dcc2f` для arm64).
Это не другая сборка ядра: строки `v6.2.1`, `1.15.0-alpha.13`, `bb574df` и теги протоколов
в ней присутствуют.

Проверено: собранный `MAProxyCore.exe core --base-dir … --working-dir … --temp-dir …
--listen 127.0.0.1:0 --mode 3 --owner-pid …` печатает `HIDDIFY_CORE_LISTEN` и
`HIDDIFY_CORE_READY` (тот же протокол, что ждёт `HiddifyDesktopCore`) и корректно
останавливается по закрытию stdin.

## Границы ответственности

- Исходники Hiddify-core в репозиторий MA Proxy не входят; в репозитории только
  собранные бинарники (через Git LFS для крупных файлов) и эта инструкция.
- Секреты upstream (`HIDDIFY_PRIVATE_KEY`, `PSIPHON_CONFIG`, `DIAGNOSTICS_PUBLIC_KEY`) в
  локальной сборке не заданы: бинарники не могут открывать конфигурации, зашифрованные для
  официального приложения Hiddify, и не содержат встроенного конфига Psiphon. MA Proxy
  использует обычные подписки (base64/URL) и эти функции не задействует.
- `HIDDIFY_BUILD_ID` генерируется при каждой сборке; размеры и SHA-256 локальных бинарников
  отличаются от релизных из-за другого компилятора/окружения. Совпадает только заранее
  собранный `libcronet.dll`, взятый из `sagernet/cronet-go` по закреплённому upstream коммиту.
- Патчей upstream пока нет. Если понадобится собственный патч — его нужно оформить
  отдельным diff/форком и хранить вместе с инструкцией сборки, помня о GPL-обязательствах.
- Для воспроизводимости фиксируйте коммит upstream и версии тулчейна; при обновлении
  Hiddify снова проверяйте сгенерированные protobuf-заглушки и Android-биндинги.

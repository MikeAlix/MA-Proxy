# MA Proxy 1.2.0 — Android

Дата сборки: 20.12.2026.

## Файлы

| Файл | ABI | Размер | SHA-256 |
|---|---|---:|---|
| `MA-Proxy-android-1.2.0-arm64.apk` | `arm64-v8a` | 179 314 679 байт | `28FE64CD816D54993BC8CE938921BC623BBCA0DB90A2F8547B2386D98BDA0597` |
| `MA-Proxy-android-1.2.0-universal.apk` | `arm64-v8a`, `armeabi-v7a` | 117 891 442 байт | `93D319240B13902B5A869EC27996905E888122F42B3D295657D6A627CC93E8F6` |

Пакет: `com.maproxy.app`; `versionName 1.2.0`; `versionCode 2005`; `minSdk 24`; `targetSdk` и
`compileSdk 36`; label `MA Proxy`.

## Подпись

- alias `maproxy`, `PrivateKeyEntry`, RSA 2048, `SHA256withRSA`;
- сертификат: `CN=MA Proxy, OU=Android, O=MA Proxy, L=Moscow, C=RU`;
- SHA-256: `A7:EC:05:6C:5A:2A:5F:AE:97:D6:30:F8:60:F3:17:8C:1F:A7:5C:E3:12:B3:A0:14:B5:F5:F3:81:31:58:BC:5F`;
- срок действия: 19.12.2026 — 11.12.2056;
- используется тот же сертификат, что и у предыдущих сборок; обновление поверх установленной
  версии с той же подписью сохраняет цепочку обновлений.

APK подписаны через `key.properties` / `maproxy-release.jks`. После Gradle выполнена повторная
подпись `apksigner` с JAR-подписью (v1) и сохранением v2/v3. Проверка:

- `apksigner verify --verbose --print-certs`: `Verifies`, v2 — true, v3 — true;
- `apksigner verify --verbose --min-sdk-version 21 --max-sdk-version 23`: v1 — true;
- `zipalign -c -P 16 4`: успешно.

Примечание: при обычном `apksigner verify` для `minSdk 24` строка v1 показывает `false`, потому
что v1 не входит в диапазон проверяемых API; для диапазона 21–23 v1 проверяется как `true`, а
файлы `META-INF/MAPROXY.SF` и `META-INF/MAPROXY.RSA` присутствуют в APK.

## Упаковка

- `arm64`: только `arm64-v8a`, native-библиотеки хранятся без сжатия (`extractNativeLibs=false`).
- `universal`: `arm64-v8a` + `armeabi-v7a`, native-библиотеки сжаты для меньшего размера.
- В обоих APK есть `libhiddify-core.so`, `libapp.so`, `libflutter.so`, `libcnativeapi.so`,
  `libdartjni.so`; x86/x86_64 исключены.
- Merged manifest: `MaVpnService` с `BIND_VPN_SERVICE`, `foregroundServiceType=specialUse`,
  `SUPPORTS_ALWAYS_ON=true`; `allowBackup=false`; `usesCleartextTraffic=false`.

## Установка

```powershell
adb install -r .\dist\MA-Proxy-android-1.2.0-arm64.apk
# или
.\dist\install-android.bat
```

`install-android.bat` ищет `adb` в `PATH`, `ANDROID_HOME\platform-tools` или
`D:\tools\android-sdk\platform-tools`. Для установки на телефон нужно разрешить установку из
неизвестных источников/USB-отладку. `universal` — запасной вариант для 32-битных ARM-устройств.

## Что проверено и что нет

- Проверены сборка, подпись, `zipalign`, ABI, `versionCode/versionName`, SDK и merged manifest.
- В этот прогон **не выполнялся** запуск APK на реальном ARM64-телефоне или эмуляторе: подключённых
  Android-устройств нет. Перед публикацией нужен тест установки, VPN consent, TUN, фоновой работы,
  Always-on и OEM-разрешений на устройстве.
- Пароли keystore перевыпущены 20.12.2026; старый пароль из документации больше не действует.
  `key.properties` и JKS остаются локальными, исключены из Git; не передавайте их вместе с APK.

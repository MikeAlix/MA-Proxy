# MA Proxy 1.2.1 — Android

Дата сборки: 21.12.2026.

## Файлы

| Файл | ABI | Размер | SHA-256 |
|---|---|---:|---|
| `MA-Proxy-android-1.2.1-arm64.apk` | `arm64-v8a` | 179 314 679 байт | `7AC0BE440B4B1517BBAFEF6A703CFBFEB84DB6E73B64AE4FA42E9C9EB1E532A0` |
| `MA-Proxy-android-1.2.1-universal.apk` | `arm64-v8a`, `armeabi-v7a` | 117 891 442 байт | `CC2326C1C28EC8D618390407490911D8FA2C68F3DCD7C62891B41ADA8DD7102A` |

Пакет: `com.maproxy.app`; `versionName 1.2.1`; `versionCode 2006`; `minSdk 24`; `targetSdk` и
`compileSdk 36`; label `MA Proxy`.

## Изменения

Функциональных изменений Android в 1.2.1 нет. Версия синхронизирована с Windows-релизом;
исправление автоподключения относится только к Windows.

## Подпись

- alias `maproxy`, `PrivateKeyEntry`, RSA 2048, `SHA256withRSA`;
- SHA-256 сертификата: `A7:EC:05:6C:5A:2A:5F:AE:97:D6:30:F8:60:F3:17:8C:1F:A7:5C:E3:12:B3:A0:14:B5:F5:F3:81:31:58:BC:5F`;
- сертификат тот же, что у 1.2.0; обновление устанавливается поверх.
- Подписи v2/v3 подтверждены; JAR-подпись v1 проверена для диапазона API 21–23;
  `zipalign -c -P 16 4` успешен.

## Установка

```powershell
adb install -r .\dist\MA-Proxy-android-1.2.1-arm64.apk
# или
.\dist\install-android.bat
```

## Проверено

- Сборка, подпись, `zipalign`, ABI, `versionCode/versionName` и SDK.
- Запуск APK на реальном ARM64-телефоне или эмуляторе в этот прогон не выполнялся.

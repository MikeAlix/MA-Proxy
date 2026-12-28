# MA Proxy 1.7.0 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.7.0+17`;
- `MA-Proxy-android-1.7.0-arm64.apk` — **основной** Android APK: компактный arm64 (около 58,6 МБ, сжатые native-библиотеки, `versionCode 2017`);
- `MA-Proxy-android-1.7.0-arm64-uncompressed.apk` — arm64 APK с несжатыми библиотеками (158 МБ);
- `MA-Proxy-android-1.7.0-universal.apk` — Android APK для arm64-v8a + armeabi-v7a (114 МБ);
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.7.0.md`, `RELEASE-ANDROID-1.7.0.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

В 1.7.0 добавлены WARP-цепочка, Xray-совместимый разбор, расширенные TLS-параметры,
подписи новых протоколов и подготовка DNS-туннелей. Серверная часть DNS-туннелей в
установщик не входит.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

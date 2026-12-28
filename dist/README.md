# MA Proxy 1.6.0 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.6.0+16`;
- `MA-Proxy-android-1.6.0-arm64.apk` — **основной** Android APK: компактный arm64 (около 58,5 МБ, сжатые native-библиотеки, `versionCode 2016`);
- `MA-Proxy-android-1.6.0-arm64-uncompressed.apk` — arm64 APK с несжатыми библиотеками (158 МБ);
- `MA-Proxy-android-1.6.0-universal.apk` — Android APK для arm64-v8a + armeabi-v7a (113,8 МБ);
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.6.0.md`, `RELEASE-ANDROID-1.6.0.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

В 1.6.0 добавлен слой абстракции ядра `CoreBackend`, а Hiddify-core 6.2.1 собран из
исходников upstream. Подробности — в release notes и `docs/CORE_ABSTRACTION.md`,
`docs/HIDDIFY_CORE_BUILD.md`.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

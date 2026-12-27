# MA Proxy 1.5.1 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.5.1+15`;
- `MA-Proxy-android-1.5.1-arm64.apk` — **основной** Android APK: компактный arm64 (около 58,5 МБ, сжатые native-библиотеки, `versionCode 2015`);
- `MA-Proxy-android-1.5.1-arm64-uncompressed.apk` — arm64 APK с несжатыми библиотеками (158 МБ, без распаковки при установке);
- `MA-Proxy-android-1.5.1-universal.apk` — Android APK для arm64-v8a + armeabi-v7a (113,8 МБ);
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.5.1.md`, `RELEASE-ANDROID-1.5.1.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

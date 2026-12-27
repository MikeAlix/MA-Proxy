# MA Proxy 1.5.0 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.5.0+14`;
- `MA-Proxy-android-1.5.0-arm64.apk` — основной Android APK (arm64-v8a, `versionCode 2014`);
- `MA-Proxy-android-1.5.0-universal.apk` — Android APK для arm64-v8a + armeabi-v7a;
- `MA-Proxy-android-1.5.0-arm64-legacy.apk` — компактный arm64-вариант (58,5 МБ, сжатые native-библиотеки) на случай проблем с установщиком;
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.5.0.md`, `RELEASE-ANDROID-1.5.0.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

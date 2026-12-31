# MA Proxy 1.8.12 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.8.12+37`;
- `MA-Proxy-android-1.8.12-arm64.apk` — **основной** Android APK: компактный arm64 (около 56 МБ, сжатые native-библиотеки, `versionCode 2037`);
- `MA-Proxy-android-1.8.12-arm64-uncompressed.apk` — arm64 APK с несжатыми библиотеками (158 МБ);
- `MA-Proxy-android-1.8.12-universal.apk` — Android APK для arm64-v8a + armeabi-v7a (114 МБ);
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.8.12.md`, `RELEASE-ANDROID-1.8.12.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

В 1.8.12 URL-проверка по умолчанию идёт на Google `generate_204`, а ядро
само добавляет fallback-адреса Apple/Cloudflare/Google.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

# MA Proxy 1.3.2 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.3.2+10`;
- `MA-Proxy-android-1.3.2-arm64.apk` — основной Android APK (arm64-v8a, `versionCode 2010`);
- `MA-Proxy-android-1.3.2-universal.apk` — Android APK для arm64-v8a + armeabi-v7a;
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.3.2.md`, `RELEASE-ANDROID-1.3.2.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

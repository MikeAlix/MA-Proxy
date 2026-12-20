# MA Proxy 1.2.0 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.2.0+5`;
- `MA-Proxy-android-1.2.0-arm64.apk` — основной Android APK (arm64-v8a, `versionCode 2005`);
- `MA-Proxy-android-1.2.0-universal.apk` — Android APK для arm64-v8a + armeabi-v7a;
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.2.0.md`, `RELEASE-ANDROID-1.2.0.md` — состав, проверки и ограничения;
- `SHA256SUMS.txt` — контрольные суммы.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

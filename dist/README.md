# MA Proxy 1.2.2 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.2.2+7`;
- `MA-Proxy-android-1.2.2-arm64.apk` — основной Android APK (arm64-v8a, `versionCode 2007`);
- `MA-Proxy-android-1.2.2-universal.apk` — Android APK для arm64-v8a + armeabi-v7a;
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.2.2.md`, `RELEASE-ANDROID-1.2.2.md` — состав, проверки и ограничения текущей версии;
- `RELEASE-1.2.1.md`, `RELEASE-ANDROID-1.2.1.md`, `RELEASE-1.2.0.md`, `RELEASE-ANDROID-1.2.0.md`
  и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

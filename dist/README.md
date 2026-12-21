# MA Proxy 1.2.1 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.2.1+6` (автоподключение после входа в Windows);
- `MA-Proxy-android-1.2.1-arm64.apk` — основной Android APK (arm64-v8a, `versionCode 2006`);
- `MA-Proxy-android-1.2.1-universal.apk` — Android APK для arm64-v8a + armeabi-v7a;
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.2.1.md`, `RELEASE-ANDROID-1.2.1.md` — состав, проверки и ограничения текущей версии;
- `RELEASE-1.2.0.md`, `RELEASE-ANDROID-1.2.0.md` и APK 1.2.0 — архив предыдущего релиза;
- `SHA256SUMS.txt` — контрольные суммы.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

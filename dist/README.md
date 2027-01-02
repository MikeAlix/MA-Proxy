# MA Proxy 1.8.23 — готовые сборки

Содержимое папки:

- `MA-Proxy-portable-win64.zip` — Windows portable, версия `1.8.23+48`;
- `MA-Proxy-android-1.8.23-arm64.apk` — **основной** Android APK: компактный arm64 (около 56 МБ, сжатые native-библиотеки, `versionCode 2048`);
- `MA-Proxy-android-1.8.23-arm64-uncompressed.apk` — arm64 APK с несжатыми библиотеками (158 МБ);
- `MA-Proxy-android-1.8.23-universal.apk` — Android APK для arm64-v8a + armeabi-v7a (114 МБ);
- `install-android.bat` — помощник установки через ADB;
- `RELEASE-1.8.23.md`, `RELEASE-ANDROID-1.8.23.md` — состав, проверки и ограничения текущей версии;
- release-notes и APK предыдущих версий — архив;
- `SHA256SUMS.txt` — контрольные суммы текущих файлов.

В 1.8.23 добавлено автопереподключение на уровне приложения: контроль ядра и
выбранного узла, повторные попытки при разрыве/отсутствии сети, перезапуск VPN
после перезагрузки или обновления приложения без Android Always-on VPN.
Android 10+ по-прежнему скачивает обновление в публичную папку Downloads.

Бинарники (ZIP/APK) исключены из Git как генерируемый результат; release-notes,
`SHA256SUMS.txt` и `install-android.bat` версионируются. Исходники и скрипты сборки находятся в
корне репозитория. Пароли и keystore в `dist/` не входят.

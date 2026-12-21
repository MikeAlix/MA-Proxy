# Выпуск новой версии

Релиз MA Proxy состоит из Git-тега `vX.Y.Z`, GitHub Release и приложенных к нему бинарников.
Исходники и release notes версионируются, APK/ZIP в Git не коммитятся.

## 1. Подготовить версию

1. Поднять версию в [`../thin_vpn/pubspec.yaml`](../thin_vpn/pubspec.yaml), например:
   `version: 1.2.3+8`.
   - Windows получит версию `1.2.3+8`.
   - Android: `versionName 1.2.3`, `versionCode = 2000 + 8 = 2008`.
2. Описать изменения в `docs/releases/v1.2.3.md` (файл создаётся вручную по образцу
   [`releases/v1.2.0.md`](releases/v1.2.0.md)). Это тело GitHub Release.
3. При необходимости обновить README и `thin_vpn/README.md`.

## 2. Собрать и проверить

```powershell
. .\scripts\dev-env.ps1
.\scripts\build-all.ps1
```

Скрипт выполнит `flutter pub get`, `flutter analyze`, `flutter test`, соберёт Windows portable и
Android APK (arm64 + universal), переподпишет APK схемами v1+v2+v3 и обновит
`dist/SHA256SUMS.txt`.

Если сборки запускались по отдельности, после них выполните:

```powershell
.\scripts\update-checksums.ps1
```

Проверьте, что `dist/` содержит:

- `MA-Proxy-portable-win64.zip`;
- `MA-Proxy-android-<версия>-arm64.apk`;
- `MA-Proxy-android-<версия>-universal.apk`;
- `SHA256SUMS.txt` и `install-android.bat`.

## 3. Зафиксировать и отправить в GitHub

```powershell
git add -A
git commit -m "release: MA Proxy 1.2.3"
git push origin main
```

APK/ZIP должны остаться вне индекса: они исключены в `.gitignore`.

## 4. Опубликовать GitHub Release

Убедитесь, что GitHub CLI авторизован (`gh auth status`), затем:

```powershell
.\scripts\publish-release.ps1 -Version 1.2.3
```

Скрипт:

- проверяет чистоту рабочей копии, синхронность `main` с `origin/main` и контрольные суммы;
- создаёт и отправляет аннотированный тег `v1.2.3`;
- создаёт GitHub Release с заголовком `MA Proxy 1.2.3`, телом из `docs/releases/v1.2.3.md` и
  ассетами: Windows ZIP, два APK, `SHA256SUMS.txt`, `install-android.bat`.

Флаги `-Draft` и `-Prerelease` создают черновик или предрелиз.

## 5. Проверить результат

```powershell
gh release view v1.2.3 --repo MikeAlix/MA-Proxy
gh release view v1.2.3 --repo MikeAlix/MA-Proxy --json url,assets
```

Убедитесь, что в Release видны все ассеты, а `SHA256SUMS.txt` соответствует скачанным файлам.

## Обновление Hiddify-core

Если новая версия ядра меняет `thin_vpn/android/app/libs/hiddify-core.aar` или
`thin_vpn/core/win64/hiddify-core.dll`, просто замените файлы по тем же путям: `.gitattributes`
хранит их через Git LFS. APK и ZIP по-прежнему публикуйте только в GitHub Releases. Учитывайте
квоту Git LFS: каждый новый крупный объект расходует место в хранилище.

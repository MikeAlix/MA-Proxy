# Участие в разработке

MA Proxy распространяется под GNU GPL v3 или более поздней версии. Отправляя изменения, вы
соглашаетесь на их публикацию под этой лицензией.

## Перед изменениями

1. Проверьте открытые issues и обсуждения.
2. Для заметных изменений сначала создайте issue с описанием сценария и платформы.
3. Не прикладывайте `key.properties`, keystore, пароли, токены, реальные подписки и VPN-конфиги.

## Локальная проверка

```powershell
. .\scripts\dev-env.ps1
cd thin_vpn
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
```

Сборка и упаковка:

```powershell
.\scripts\build-all.ps1
```

Требования к окружению, Git LFS и особенности подписи — в [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md).

## Pull request

- Опишите, что изменено и почему; укажите затронутые платформы (Windows/Android).
- Приложите шаги проверки и, если возможно, скриншоты для UI-изменений.
- Не коммитьте `dist/`-бинарники, `build/`, `.dart_tool/` и секреты.
- Для изменений релизного процесса обновите `docs/RELEASING.md`.

# Слой абстракции ядра

MA Proxy отделяет приложение от конкретного движка через контракт `CoreBackend`.
UI, `AppController` и продуктовые правила работают только с моделями MA Proxy; Hiddify
находится в адаптерах. Это позволяет добавить другое ядро, не переписывая интерфейс,
автовыбор, подписки и настройки.

## Поток вызовов

```
UI / AppController
      │
      ▼
lib/core/core_contract.dart      CoreBackend, CoreState, CoreStatus, CoreAutoGroup,
      │                          CoreTrafficInfo, CoreParsedProfile, CoreSubscription
      ▼
lib/core/core_factory.dart       единственное место выбора реализации
      │
      ├── lib/core/hiddify/hiddify_desktop_core.dart   Hiddify: процесс + gRPC
      └── lib/core/hiddify/hiddify_android_core.dart   Hiddify: in-process AAR + gRPC
                │
                ├── hiddify_models.dart    protobuf → CoreStatus/CoreAutoGroup/CoreTrafficInfo
                ├── hiddify_config.dart    VpnProfile → конфиг Hiddify
                └── hiddify_settings.dart  AppSettings → JSON Hiddify
```

`AppController` принимает `CoreBackend` через конструктор (параметр `coreBackend`) и в
обычном запуске получает его из фабрики. В тестах вместо ядра можно передать fake.

## Что стало нейтральным

- **Состояние и ошибки:** `CoreState`, `CoreStatus`, `CoreException`, `CoreStartResult`.
- **Автовыбор:** `CoreAutoGroup` и `CoreGroupItem`. Политика `auto_select_policy.dart`
  больше не знает Hiddify-типы и не оперирует именами групп `lowest`/`balance`/`select`.
  Адаптер сам превращает ответы Hiddify в снимок кандидатов с `selectedTag`.
- **Трафик:** `CoreTrafficInfo` (`downlinkTotal`, `uplinkTotal`).
- **Профили и подписки:** `CoreParsedProfile`, `CoreSubscription`; приложение передаёт
  адаптеру `List<VpnProfile>`, а не готовый JSON Hiddify. Формат конфигурации генерирует
  адаптер (`hiddify_config.dart`).
- **Настройки:** `lib/settings.dart` содержит только `AppSettings`; сборка JSON Hiddify
  вынесена в `core/hiddify/hiddify_settings.dart`.
- **Управление узлами:** приложение вызывает `selectAuto()` / `selectNode(tag)`, а не
  `selectOutbound('select', 'lowest')`.

## Android: граница TUN

`MaVpnService` — код приложения (VPN consent, foreground service, per-app allowlist,
уведомления) — теперь принимает нейтральный `MaTunnelConfig`/`MaRoute` из
`MaTunnelConfig.kt` и не импортирует `com.hiddify.core.*`.

`MaProxyPlugin.kt` (Flutter-плагин) тоже больше не импортирует Hiddify: его lifecycle-вызовы
идут через нейтральный `MaCoreHost` (`MaCoreHost.kt`) и фабрику `MaCoreRuntime`.
Hiddify-реализация — `HiddifyCoreHost.kt`; она запускает `setupWithPlatform` и закрывает core.

Hiddify-адаптер `MaPlatform.kt` реализует `com.hiddify.core.PlatformInterface` и переводит
`TunOptions` в `MaTunnelConfig`; `MaPlatform.openTun()` передаёт его в
`MaVpnService.openTun(MaTunnelConfig)`.

## Что пока остаётся Hiddify-специфичным

Это границы адаптеров, а не приложения:

- `core/hiddify/**` и сгенерированные protobuf-клиенты `lib/hiddify/generated/**`;
- `android/.../HiddifyCoreHost.kt` — lifecycle Hiddify за `MaCoreHost`;
- `android/.../MaPlatform.kt` — реализация `PlatformInterface` Hiddify;
- `AndroidBridge.setup/closeCore/getGrpcPort` — низкоуровневый мост к in-process ядру;
- `core_factory.dart` / `MaCoreRuntime` — выбор реализации.

## Как добавить второе ядро

1. Реализовать `CoreBackend` (для Android при необходимости ещё `AndroidCoreBackend`):
   запуск/останов, `applySettings`, `start(profiles, name)`, `parseContent`,
   `fetchSubscription`, `selectAuto`/`selectNode`, URL/скоростные тесты, три потока
   `watchCoreInfo`/`watchAutoGroup`/`watchSystemInfo`, `ping`, `shutdown`.
2. Если ядро Android использует свой VPN-транспорт/нативный слой, реализовать адаптер,
   который отдаёт `MaTunnelConfig` в существующий `MaVpnService`; UI и
   `MaVpnService` при этом не меняются.
3. Добавить ветку в `core_factory.dart` (позже — выбор из настройки/сборки).
4. Добавить fake-тесты и контрактные smoke-тесты; `AppController` не меняется.

## Тесты

- `test/settings_test.dart` — настройки (включая Hiddify-специфичный JSON),
  автовыбор и модель: 20 тестов.
- `test/core_abstraction_test.dart` — DI `AppController` с `FakeCoreBackend`, маппинг
  Hiddify-состояний/групп/трафика в нейтральные модели: 4 теста.
- `test/support/fake_core_backend.dart` — in-memory реализация контракта для будущих
  поведенческих тестов контроллера.

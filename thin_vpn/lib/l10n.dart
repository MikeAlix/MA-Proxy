import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';

import 'app_version.dart';

enum AppLanguage { ru, en }

AppLanguage languageFromCode(String? code) =>
    code == 'en' ? AppLanguage.en : AppLanguage.ru;

String languageCode(AppLanguage language) =>
    language == AppLanguage.en ? 'en' : 'ru';

/// All user-visible text of MA Proxy in Russian and English.
///
/// UI code reads it with `L.of(context)`; code without a BuildContext (the
/// controller and the tray menu) creates `L(settings.language)` directly.
class L {
  const L(this.language);

  final AppLanguage language;

  bool get isRu => language == AppLanguage.ru;

  String _t(String ru, String en) => isRu ? ru : en;

  static L of(BuildContext context) => AppLanguageScope.of(context);

  // -------------------------------------------------------------------------
  // Common

  String get appName => 'MA Proxy';
  String get tagline => Platform.isAndroid
      ? _t('Простой клиент для Android', 'A simple VPN client for Android')
      : _t('Простой клиент для Windows', 'A simple VPN client for Windows');
  String get appSubtitle => tagline;
  String get brandMotto => 'MAX ANONIM PROXY';
  String get brandHeaderLine => tagline;
  String get navHome => _t('Главная', 'Home');
  String get navServers => _t('Подписки', 'Subscriptions');
  String get navSettings => _t('Настройки', 'Settings');
  String get cancel => _t('Отмена', 'Cancel');
  String get apply => _t('Применить', 'Apply');
  String get save => _t('Сохранить', 'Save');
  String get add => _t('Добавить', 'Add');
  String get delete => _t('Удалить', 'Delete');
  String get close => _t('Закрыть', 'Close');
  String get remove => _t('Убрать', 'Remove');
  String get dismiss => _t('Скрыть', 'Dismiss');

  // -------------------------------------------------------------------------
  // Counts and units

  String serversCount(int n) => isRu
      ? '$n ${_ruPlural(n, 'сервер', 'сервера', 'серверов')}'
      : '$n ${n == 1 ? 'server' : 'servers'}';

  String subscriptionsCount(int n) => isRu
      ? '$n ${_ruPlural(n, 'подписка', 'подписки', 'подписок')}'
      : '$n ${n == 1 ? 'subscription' : 'subscriptions'}';

  String activeSubsCount(int n) => isRu
      ? '$n ${_ruPlural(n, 'активная подписка', 'активные подписки', 'активных подписок')}'
      : '$n active ${n == 1 ? 'subscription' : 'subscriptions'}';

  /// Full "2 подписки · 9 серверов" / "2 subscriptions · 9 servers".
  String activeStats(int profiles, int servers) =>
      '${subscriptionsCount(profiles)} · ${serversCount(servers)}';

  /// Full "9 серверов · 2 активные подписки" / "9 servers · 2 active subscriptions".
  String serversSubtitle(int servers, int activeProfiles) =>
      '${serversCount(servers)} · ${activeSubsCount(activeProfiles)}';

  String trafficTotal(String value) => _t('Всего $value', 'Total $value');
  String delayMs(int ms) => _t('$ms мс', '$ms ms');

  // -------------------------------------------------------------------------
  // Status and connection

  String get statusConnected => _t('Подключено', 'Connected');
  String get statusConnecting => _t('Подключение…', 'Connecting…');
  String get statusDisconnecting => _t('Отключение…', 'Disconnecting…');
  String get statusError => _t('Ошибка', 'Error');
  String get statusDisconnected => _t('Отключено', 'Disconnected');
  String get connect => _t('Подключить', 'Connect');
  String get disconnect => _t('Отключить', 'Disconnect');
  String get busyConnecting => _t('Подключаемся…', 'Connecting…');
  String get busyDisconnecting => _t('Отключаемся…', 'Disconnecting…');
  String get connectVpn => _t('Подключить VPN', 'Connect VPN');
  String get disconnectVpn => _t('Отключить VPN', 'Disconnect VPN');

  // -------------------------------------------------------------------------
  // Home

  String get autoBestTitle => _t('Авто (лучший)', 'Auto (best)');
  String get autoBestSubtitle =>
      _t('Самый быстрый доступный сервер', 'The fastest available server');
  String get autoBestOffSubtitle =>
      _t('Автовыбор выключен', 'Auto-select is off');
  String get autoBestTapToEnable => _t(
    'Нажмите, чтобы вернуться к автовыбору',
    'Tap to return to auto-select',
  );
  String get autoSelectHintOff => _t(
    'Автовыбор выключен — выберите сервер вручную',
    'Auto-select is off — choose a server manually',
  );
  String get autoSelectEnableHint => _t(
    'Автовыбор выключен — включите его или выберите сервер вручную',
    'Auto-select is off — turn it on or choose a server manually',
  );
  String get autoSelectSwitchLabel => _t('Автовыбор', 'Auto-select');
  String get settingsProtocolRotation =>
      _t('Ротация протоколов', 'Protocol rotation');
  String get protocolRotationSubtitle => _t(
    'По очереди переключать доступные протоколы, чтобы снизить нагрузку',
    'Rotate through available protocols to reduce load',
  );
  String protocolRotationValue(int hours) {
    if (hours <= 0) return _t('Выключена', 'Off');
    if (hours >= 24) return _t('Каждые 24 часа', 'Every 24 hours');
    return _t('Каждые 12 часов', 'Every 12 hours');
  }
  String get protocolRotationDialogTitle =>
      _t('Ротация протоколов', 'Protocol rotation');
  String get protocolRotationOffSubtitle => _t(
    'Не переключать протоколы принудительно — только по качеству',
    'Do not rotate protocols — choose by quality only',
  );
  String get protocolRotation12hSubtitle => _t(
    'Раз в 12 часов переключаться на следующий доступный протокол',
    'Switch to the next available protocol every 12 hours',
  );
  String get protocolRotation24hSubtitle => _t(
    'Раз в 24 часа переключаться на следующий доступный протокол',
    'Switch to the next available protocol every 24 hours',
  );
  String get protocolRotationNote => _t(
    'SSH остаётся резервом и в ротацию не входит. Ручной выбор не ограничен.',
    'SSH remains a reserve and is not rotated. Manual selection is not affected.',
  );
  String get serverNotChosen => _t('Сервер не выбран', 'No server selected');
  String get serversNotAdded => _t('Серверы не добавлены', 'No servers added');
  String get autoChooseOnConnect =>
      _t('Автовыбор при подключении', 'Auto-selected on connect');
  String get chooseServerInList =>
      _t('Выберите сервер в списке', 'Choose a server in the list');
  String get addSubscriptionOrKey =>
      _t('Добавьте подписку или ключ', 'Add a subscription or a key');
  String get noServersSummary =>
      _t('Нет добавленных серверов', 'No servers added');
  String get noAvailableTitle =>
      _t('Пока нет доступных серверов', 'No available servers yet');
  String get noAvailableMessage => _t(
    'Ядро проверяет узлы. Попробуйте обновить подписку или выбрать другой сервер.',
    'The core is checking nodes. Try refreshing the subscription or choosing another server.',
  );
  String get addSubscription => _t('Добавить подписку', 'Add subscription');
  String get addSubscriptionShort => _t('Подписка', 'Subscription');
  String get manageSubscriptions => _t('Подписки', 'Subscriptions');
  String get subscriptions => _t('Подписки', 'Subscriptions');
  String get trafficDownload => _t('Загрузка', 'Download');
  String get trafficUpload => _t('Отдача', 'Upload');
  String get themeToggleTooltip => _t('Переключить тему', 'Toggle theme');
  String get quickActions => _t('Быстрые действия', 'Quick actions');

  // -------------------------------------------------------------------------
  // Servers page

  String get servers => _t('Серверы', 'Servers');
  String get noServersAvailable =>
      _t('Нет доступных серверов', 'No available servers');
  String get serversEmptyTitle => _t('Добавьте подписку', 'Add a subscription');
  String get serversEmptyMessage => _t(
    'Вставьте ключ из буфера, укажите ссылку на подписку или выберите файл.',
    'Paste a key from the clipboard, enter a subscription link, or choose a file.',
  );
  String get chooseServer => _t('Выберите сервер', 'Choose a server');
  String get noServersFilter =>
      _t('Нет серверов по выбранному фильтру', 'No servers match the filter');
  String get searchServer => _t('Поиск сервера', 'Search servers');
  String get allProtocols => _t('Все', 'All');
  String get subscriptionsTooltip => _t('Подписки', 'Subscriptions');
  String get addSubscriptionTooltip =>
      _t('Добавить подписку', 'Add subscription');
  String get autoSelectTooltip => _t('Автовыбор сервера', 'Auto-select server');

  // -------------------------------------------------------------------------
  // Settings

  String get settings => _t('Настройки', 'Settings');
  String get settingsNetwork => _t('Сеть', 'Network');
  String get settingsDnsLabel =>
      _t('DNS для зарубежных сайтов', 'DNS for foreign sites');
  String get settingsDnsCustomNotSet =>
      _t('Свой адрес не задан', 'No custom address set');
  String get settingsCustomDnsHint => 'https://…/dns-query';
  String get dnsPresetCustom => _t('Свой адрес', 'Custom address');
  String dnsPresetDescription(String id) {
    switch (id) {
      case 'cloudflare':
        return _t(
          'DoH, шифрованный, без фильтрации — рекомендуется; при недоступности используется следующий DNS',
          'DoH, encrypted, no filtering — recommended; falls back to the next DNS if unavailable',
        );
      case 'google':
        return _t(
          'DNS over TCP, простой и максимально совместимый',
          'DNS over TCP, simple and most compatible',
        );
      case 'quad9':
        return _t(
          'DNS over TCP, блокирует вредоносные домены',
          'DNS over TCP, blocks malicious domains',
        );
      case 'adguard':
        return _t(
          'DoH с фильтрацией рекламы и трекеров',
          'DoH with ad and tracker filtering',
        );
      default:
        return _t(
          'Свой DoH/TCP DNS-сервер',
          'Custom DoH/TCP DNS server',
        );
    }
  }
  String get settingsRussianDomains =>
      _t('Российские домены', 'Russian domains');
  String get domainRuDirectTitle =>
      _t('Российские — напрямую', 'Russian — direct');
  String get domainRuDirectSubtitle => _t(
    'Российские сайты идут напрямую с системным DNS, остальное — через прокси.',
    'Russian sites go direct with the system DNS, everything else through the proxy.',
  );
  String get domainRuDirectShort => _t(
    'Напрямую, системный DNS. Остальное — через прокси.',
    'Direct, system DNS. Everything else through the proxy.',
  );
  String get domainAllProxyTitle =>
      _t('Все домены — через прокси', 'All domains — through the proxy');
  String get domainAllProxySubtitle => _t(
    'Включая российские сайты: весь трафик идёт через выбранный сервер.',
    'Including Russian sites: all traffic goes through the selected server.',
  );
  String get domainAllProxyShort => _t(
    'Весь трафик, включая российские сайты, идёт через прокси.',
    'All traffic, including Russian sites, goes through the proxy.',
  );
  String get settingsDomainDialogTitle =>
      _t('Российские домены', 'Russian domains');
  String get settingsApplication => _t('Приложение', 'Application');
  String get settingsAutoStart => _t('Автозагрузка', 'Launch at startup');
  String get settingsAutoStartSubtitle =>
      _t('Запуск и подключение при входе', 'Launch and connect at sign-in');
  String get settingsAutoStartTrayNote => _t(
    'При автозагрузке приложение откроется в трее и подключится, если есть активные серверы',
    'At startup the app opens in the tray and connects if active servers are available',
  );
  String get settingsTheme => _t('Тема', 'Theme');
  String get settingsLanguage => _t('Язык', 'Language');
  String get languageRussian => 'Русский';
  String get languageEnglish => 'English';
  String get themeSystem => _t('Системная', 'System');
  String get themeSystemShort => _t('Система', 'System');
  String get themeLight => _t('Светлая', 'Light');
  String get themeDark => _t('Тёмная', 'Dark');
  String get settingsApps => _t('Приложения', 'Applications');
  String get perAppTitle =>
      _t('Только выбранные приложения', 'Selected applications only');
  String get perAppSubtitle => _t(
    'Их трафик идёт через прокси, остальные приложения — напрямую. Российские сайты остаются напрямую для всех.',
    'Only their traffic goes through the proxy; other apps connect directly. Russian sites stay direct for everyone.',
  );
  String get perAppSubtitleAllProxy => _t(
    'Их трафик идёт через прокси, остальные приложения — напрямую.',
    'Only their traffic goes through the proxy; other apps connect directly.',
  );
  String get perAppNone => _t(
    'Приложения не выбраны — правило пока не действует.',
    'No apps selected — the rule is not active yet.',
  );
  String get addApp => _t('Добавить приложение', 'Add application');
  String get removeAppTooltip => _t('Убрать', 'Remove');
  String get settingsResilience => _t('Устойчивость', 'Resilience');
  String get settingsAdvanced =>
      _t('Дополнительные настройки', 'Advanced settings');
  String get settingsAdvancedSubtitle => _t(
    'Мобильный профиль, TLS-фрагментация, адрес проверки и TLS-параметры',
    'Mobile profile, TLS fragmentation, test address and TLS parameters',
  );
  String get settingsMobileProfile => _t('Мобильный профиль', 'Mobile profile');
  String get settingsMobileProfileSubtitle => _t(
    'На мобильной сети: TCP/TLS в приоритете, проверка каждые 60 с',
    'On cellular: prefer TCP/TLS, test every 60 s',
  );
  String get settingsRussianTestUrl =>
      _t('Адрес проверки (Россия)', 'Test address (Russia)');
  String get settingsRussianTestUrlHelp => _t(
    'HTTPS-адрес, доступный из России. Используется для проверки доступности серверов.',
    'An HTTPS address reachable from Russia, used for server availability checks.',
  );
  String get settingsTlsFragment =>
      _t('TLS-фрагментация (DPI)', 'TLS fragmentation (DPI)');
  String get settingsTlsFragmentSubtitle => _t(
    'Дробление TLS и mixed-case SNI; включено по умолчанию',
    'Split TLS and mixed-case SNI; enabled by default',
  );
  String get settingsEngine =>
      _t('Ядро и совместимость', 'Engine & compatibility');
  String get settingsTlsAdvanced =>
      _t('Дополнительные TLS-параметры', 'Advanced TLS parameters');
  String get settingsTlsAdvancedSubtitle => _t(
    'Фрагментация и spoof SNI',
    'Fragmentation and SNI spoof',
  );
  String get tlsAdvancedDialogTitle =>
      _t('Дополнительные TLS-параметры', 'Advanced TLS parameters');
  String get tlsFragmentSize => _t('Размер фрагмента', 'Fragment size');
  String get tlsFragmentSleep => _t('Задержка фрагмента', 'Fragment sleep');
  String get tlsFragmentRangeHint => _t('например 10-100', 'e.g. 10-100');
  String get tlsMixedSniCase => _t('Mixed-case SNI', 'Mixed-case SNI');
  String get tlsSpoof => _t('Spoof SNI', 'SNI spoof');
  String get tlsSpoofSni => _t('Фальшивый SNI', 'Fake SNI');
  String get tlsSpoofMethod => _t('Метод spoof', 'Spoof method');
  String get tlsSpoofTtl => _t('TTL для fake-ttl', 'TTL for fake-ttl');
  String get tlsAdvancedHint => _t(
    'Фрагментация и mixed-case SNI применяются к TLS-транспортам WebSocket/gRPC/HTTPUpgrade/XHTTP/HTTP; spoof — к TLS over TCP, кроме REALITY и QUIC, и не сочетается с фрагментацией. Fake-ttl работает на Android/Linux без root; остальные методы — на Windows с правами администратора.',
    'Fragmentation and mixed-case SNI apply to TLS WebSocket/gRPC/HTTPUpgrade/XHTTP/HTTP transports; spoof applies to TLS over TCP, except REALITY and QUIC, and cannot be combined with fragmentation. Fake-ttl works on Android/Linux without root; other methods need administrator rights on Windows.',
  );
  String get tlsAdvancedInvalidRange => _t(
    'Укажите диапазон вида 10-100: числа от 1 до 60000.',
    'Enter a range like 10-100: numbers from 1 to 60000.',
  );
  String get tlsAdvancedInvalidTtl => _t(
    'TTL должен быть числом от 1 до 255.',
    'TTL must be a number from 1 to 255.',
  );
  String get tlsAdvancedInvalidSni => _t(
    'Укажите фальшивый SNI, например www.google.com.',
    'Enter a fake SNI, for example www.google.com.',
  );
  String get settingsDiagnostics => _t('Диагностика', 'Diagnostics');
  String get settingsDiagnosticsSubtitle => _t(
    'Текущие задержки, скорости и сеть',
    'Current delays, speeds and network',
  );
  String get diagnosticsTitle => _t('Диагностика', 'Diagnostics');
  String get diagnosticsNetwork => _t('Сеть', 'Network');
  String get diagnosticsWifi => _t('Wi-Fi', 'Wi-Fi');
  String get diagnosticsCellular => _t('Мобильная сеть', 'Cellular');
  String get diagnosticsEthernet => _t('Ethernet', 'Ethernet');
  String get diagnosticsOtherNetwork => _t('Другая сеть', 'Other network');
  String get diagnosticsMode => _t('Автовыбор', 'Auto-select');
  String get diagnosticsCurrentServer => _t('Текущий сервер', 'Current server');
  String get diagnosticsDelay => _t('Задержка', 'Delay');
  String get diagnosticsDownloadSpeed =>
      _t('Скорость загрузки', 'Download speed');
  String get diagnosticsTestUrl => _t('Адрес проверки', 'Test address');
  String get diagnosticsNodes => _t('Узлы', 'Nodes');
  String get diagnosticsNoData => _t('Нет данных', 'No data');
  String get diagnosticsLastQuality => _t('Скоростная проверка', 'Speed probe');
  String get diagnosticsSubscription => _t('Подписка', 'Subscription');
  String get diagnosticsUpdated => _t('Обновлена', 'Updated');
  String get diagnosticsRetry => _t('Повтор обновления', 'Retry update');
  String get diagnosticsRefresh => _t('Проверить сейчас', 'Check now');
  String get diagnosticsChecking => _t('Проверяю…', 'Checking…');
  String get diagnosticsQualityOn =>
      _t('Среднее по скорости и пингу', 'Balanced speed and ping');
  String get diagnosticsManualMode =>
      _t('Ручной выбор', 'Manual selection');
  String get diagnosticsMobileActive => _t('активен', 'active');
  String get diagnosticsMobileInactive => _t('выключен', 'off');
  String get diagnosticsSpeedSource => _t(
    'Скорость: speed.cloudflare.com · URL-проверка: выбранный адрес',
    'Speed: speed.cloudflare.com · URL check: selected address',
  );
  String get settingsAbout => _t('О программе', 'About');
  String get aboutVersion => _t(
    'Версия $kAppVersion${kIsPrivateBuild ? ' Private' : ''} · движок Hiddify-core 6.2.1',
    'Version $kAppVersion${kIsPrivateBuild ? ' Private' : ''} · Hiddify-core 6.2.1 engine',
  );
  String get privateBuildBadge =>
      _t('PRIVATE-СБОРКА', 'PRIVATE BUILD');
  String get aboutSubtitle =>
      _t('Приватность · Скорость · Простота', 'Privacy · Speed · Simplicity');
  String get openDataFolder => _t('Открыть папку данных', 'Open data folder');
  String get openDataFolderSubtitle =>
      _t('Профили, настройки и логи ядра', 'Profiles, settings and core logs');
  String get settingsUpdateCheck =>
      _t('Проверить обновления', 'Check for updates');
  String get settingsUpdateChecking =>
      _t('Проверка обновлений…', 'Checking for updates…');
  String get settingsUpdateCheckSubtitle => kIsPrivateBuild
      ? _t(
          'Через сервер обновлений · автоматически раз в неделю',
          'Via update server · automatically once a week',
        )
      : _t(
          'Через GitHub · автоматически раз в неделю',
          'Via GitHub · automatically once a week',
        );
  String get settingsUpdateAvailableTitle =>
      _t('Доступно обновление', 'Update available');
  String settingsUpdateAvailable(String version) => _t(
    'Доступна версия $version',
    'Version $version is available',
  );
  String settingsPrivateUpdateNotice(String version) => _t(
    'Вышла публичная версия $version. Private-сборку обновите самостоятельно.',
    'Public version $version is out. Update the private build manually.',
  );
  String settingsPrivateUpdateAvailable(String version) => _t(
    'Доступна версия $version Private',
    'Private version $version is available',
  );
  String settingsPrivateUpdatePrompt(String version) => _t(
    'Доступна версия $version Private. Скачайте APK и установите поверх текущей сборки.',
    'Private version $version is available. Download the APK and install it over the current build.',
  );
  String get settingsUpdateUpToDate =>
      _t('Установлена последняя версия', 'You have the latest version');
  String get settingsUpdateError =>
      _t('Не удалось проверить обновления', 'Could not check for updates');
  String get settingsUpdateOpenRelease =>
      _t('Открыть релиз', 'Open release');
  String get settingsUpdateDownload =>
      _t('Скачать обновление', 'Download update');
  // -------------------------------------------------------------------------
  // Subscriptions sheet

  String get subscriptionsEmpty => _t(
    'Подписок пока нет. Добавьте ссылку, ключ из буфера или файл.',
    'No subscriptions yet. Add a link, a key from the clipboard, or a file.',
  );
  String get kindUrl => _t('Ссылка', 'Link');
  String get kindFile => _t('Файл', 'File');
  String get kindClipboard => _t('Буфер обмена', 'Clipboard');
  String get refresh => _t('Обновить', 'Refresh');
  String get rename => _t('Название', 'Rename');
  String get renameDialogTitle => _t('Название подписки', 'Subscription name');
  String get deleteConfirmTitle =>
      _t('Удалить подписку?', 'Delete subscription?');
  String deleteConfirmMessage(String name) => _t(
    '«$name» и все её серверы будут удалены.',
    '“$name” and all its servers will be deleted.',
  );
  String get profileActive => _t('Активна', 'Active');

  // -------------------------------------------------------------------------
  // Import sheet

  String get importTitle => _t('Добавить подписку', 'Add subscription');
  String get importClipboard => _t('Из буфера обмена', 'From clipboard');
  String get importClipboardSubtitle =>
      _t('Ссылка на подписку или ключ', 'Subscription link or key');
  String get importLink => _t('По ссылке', 'From link');
  String get importLinkSubtitle => _t('URL подписки', 'Subscription URL');
  String get importLinkDialogTitle =>
      _t('Ссылка на подписку', 'Subscription link');
  String get importLinkHint => 'https://…';
  String get importFile => _t('Из файла', 'From file');
  String get importFileSubtitle => _t(
    'Ключ, список ключей или конфигурация',
    'Key, key list, or configuration',
  );
  String get importFileTypeLabel =>
      _t('Подписки и конфигурации', 'Subscriptions and configurations');

  // -------------------------------------------------------------------------
  // Application picker

  String get appPickerTitle => _t('Выберите приложения', 'Choose applications');
  String get appPickerSearchHint =>
      _t('Поиск по названию или пути', 'Search by name or path');
  String get appPickerLoadError => _t(
    'Не удалось получить список приложений. Выберите .exe вручную.',
    'Could not load the application list. Choose an .exe manually.',
  );
  String get appPickerEmpty => _t('Ничего не найдено', 'Nothing found');
  String get appPickerManual =>
      _t('Выбрать .exe вручную', 'Choose an .exe manually');
  String appPickerAddCount(int n) => _t('Добавить ($n)', 'Add ($n)');
  String get programsLabel => _t('Программы', 'Programs');

  // -------------------------------------------------------------------------
  // Tray

  String get trayShow => _t('Открыть MA Proxy', 'Open MA Proxy');
  String get trayConnect => _t('Подключить', 'Connect');
  String get trayDisconnect => _t('Отключить', 'Disconnect');
  String get trayQuit => _t('Выход', 'Quit');
  String get trayBusyConnect => busyConnecting;
  String get trayBusyDisconnect => busyDisconnecting;
  String get trayTooltipConnected =>
      _t('MA Proxy — подключено', 'MA Proxy — connected');
  String get trayTooltipDisconnected =>
      _t('MA Proxy — отключено', 'MA Proxy — disconnected');
  String get trayTooltipBusy =>
      _t('MA Proxy — подключение…', 'MA Proxy — connecting…');

  // -------------------------------------------------------------------------
  // Controller errors

  String get errorConnectFailed =>
      _t('Не удалось подключиться', 'Could not connect');
  String get errorNoActiveProfiles =>
      _t('Нет активных подписок', 'No active subscriptions');
  String get errorNoServersInActive => _t(
    'В активных подписках нет серверов',
    'Active subscriptions contain no servers',
  );
  String get errorCoreStopped => _t('Ядро остановилось', 'The core stopped');
  String get errorCoreLost =>
      _t('Связь с ядром потеряна', 'Lost connection to the core');
  String get errorCoreProcessExited =>
      _t('Процесс ядра завершился', 'The core process exited');
  String get errorStartVpn =>
      _t('Не удалось запустить VPN', 'Could not start the VPN');
  String get errorSelectServer =>
      _t('Не удалось выбрать сервер', 'Could not select the server');
  String get errorStartCheck =>
      _t('Не удалось запустить проверку', 'Could not start the check');
  String get errorParseSubscription => _t(
    'Не удалось разобрать подписку или ключ',
    'Could not parse the subscription or key',
  );
  String get errorSubscriptionEmpty => _t(
    'Подписка защищена или не содержит конфигурации',
    'The subscription is protected or contains no configuration',
  );
  String get errorUnexpectedConfig => _t(
    'Ядро вернуло неожиданный формат конфигурации',
    'The core returned an unexpected configuration format',
  );
  String get errorDownloadSubscription =>
      _t('Не удалось скачать подписку', 'Could not download the subscription');
  String get errorSubscriptionHttp => _t(
    'Сервер подписки ответил ошибкой',
    'The subscription server returned an error',
  );
  String get errorUpdateCheckFailed => _t(
    'Не удалось проверить обновления',
    'Could not check for updates',
  );
  String get errorEngineMissing => _t(
    'Не найден движок MAProxyCore.exe',
    'MAProxyCore.exe engine not found',
  );
  String get errorCoreNotStarted =>
      _t('Ядро не запустилось', 'The core failed to start');
  String get errorCoreOutput =>
      _t('Ошибка чтения вывода ядра', 'Error reading the core output');
  String get errorCoreExitedEarly => _t(
    'Ядро завершилось до готовности',
    'The core exited before it became ready',
  );
  String get errorCoreStart =>
      _t('Не удалось запустить ядро', 'Could not start the core');
  String get errorClipboardEmpty =>
      _t('Буфер обмена пуст', 'Clipboard is empty');
  String get errorFileNotFound => _t('Файл не найден', 'File not found');
  String get errorInvalidUrl =>
      _t('Некорректная ссылка на подписку', 'Invalid subscription link');
  String get errorEmptyContent =>
      _t('Пустое содержимое подписки', 'Subscription content is empty');
  String get errorNoServersFound => _t(
    'В подписке не найдено ни одного сервера',
    'No servers found in the subscription',
  );
  String get errorNotLink => _t(
    'Эта подписка не ссылка; обновите её повторным импортом',
    'This subscription has no link; re-import it to refresh',
  );
  String get errorEngineFailed =>
      _t('Не удалось запустить ядро', 'Could not start the core');
  String get errorNeedAdmin => _t(
    'Недостаточно прав для подключения VPN. Запустите MA Proxy от имени администратора.',
    'Not enough privileges to connect the VPN. Run MA Proxy as administrator.',
  );
  String get defaultProfileName => _t('Подписка', 'Subscription');
  String get defaultKeyName => _t('Ключ', 'Key');
  String get allSubscriptions => _t('Все подписки', 'All subscriptions');

  // -------------------------------------------------------------------------
  // Autostart

  String get autostartFailed => _t(
    'Не удалось настроить автозагрузку',
    'Could not set up launch at startup',
  );
  String get autostartAccessDenied => _t(
    'Не удалось настроить автозагрузку: Windows не дала доступ. Запустите MA Proxy из обычной папки (не из песочницы) или от имени администратора.',
    'Could not set up launch at startup: Windows denied access. Run MA Proxy from a regular folder (not a sandbox) or as administrator.',
  );
  String autostartFailedWithDetail(String detail) => _t(
    'Не удалось настроить автозагрузку: $detail',
    'Could not set up launch at startup: $detail',
  );
  String autostartErrorWith(String detail) =>
      _t('Ошибка автозагрузки: $detail', 'Startup error: $detail');

  // -------------------------------------------------------------------------
  // UI extras (traffic, pickers, lists, units)

  String get trafficTitle => _t('Трафик', 'Traffic');
  String get trafficLive => _t('Онлайн', 'Live');
  String get trafficIdle => _t(
    'Подключитесь, чтобы видеть скорость и объём трафика',
    'Connect to see your speed and traffic totals',
  );
  String get resetFilter => _t('Сбросить фильтр', 'Reset filter');
  String get clearSearch => _t('Очистить поиск', 'Clear search');
  String get loading => _t('Загрузка…', 'Loading…');
  String get settingsSubtitle =>
      _t('Сеть, приложение и оформление', 'Network, app and appearance');
  String get perAppListTitle =>
      _t('Выбранные приложения', 'Selected applications');
  String appsCount(int n) => isRu
      ? '$n ${_ruPlural(n, 'приложение', 'приложения', 'приложений')}'
      : '$n ${n == 1 ? 'app' : 'apps'}';
  String selectedCount(int n) => _t('Выбрано: $n', 'Selected: $n');

  String get unitBytes => isRu ? 'Б' : 'B';
  String get unitKb => isRu ? 'КБ' : 'KB';
  String get unitMb => isRu ? 'МБ' : 'MB';
  String get unitGb => isRu ? 'ГБ' : 'GB';
  String get unitPerSecond => isRu ? 'с' : 's';

  // -------------------------------------------------------------------------
  // Round 2: manual ping, subscription auto-update, profile link

  String get errorPingNeedsConnection => _t(
    'Сначала подключитесь, чтобы проверить пинг',
    'Connect first to check the ping',
  );
  String get pingCheck => _t('Проверить пинг', 'Check ping');
  String get pingChecking => _t('Проверка…', 'Checking…');
  String get pingTooltip => _t('Проверить пинг серверов', 'Check server ping');

  String get settingsAutoUpdate =>
      _t('Автопроверка подписок', 'Subscription auto-update');

  /// Human label for the auto-update interval setting.
  String autoUpdateInterval(int minutes) => switch (minutes) {
    0 => _t('Выключена', 'Off'),
    30 => _t('Каждые 30 минут', 'Every 30 minutes'),
    180 => _t('Каждые 3 часа', 'Every 3 hours'),
    360 => _t('Каждые 6 часов', 'Every 6 hours'),
    720 => _t('Каждые 12 часов', 'Every 12 hours'),
    1440 => _t('Раз в сутки', 'Once a day'),
    _ => _t('Каждый час', 'Every hour'),
  };

  /// Inline status for the subscriptions sheet: «Автопроверка: каждый час»
  /// or «Автопроверка выключена».
  String autoUpdateHint(int minutes) {
    if (minutes <= 0) {
      return _t('Автопроверка выключена', 'Auto-update is off');
    }
    final ru = switch (minutes) {
      30 => 'Автопроверка: каждые 30 минут',
      180 => 'Автопроверка: каждые 3 часа',
      360 => 'Автопроверка: каждые 6 часов',
      720 => 'Автопроверка: каждые 12 часов',
      1440 => 'Автопроверка: раз в сутки',
      _ => 'Автопроверка: каждый час',
    };
    final en = switch (minutes) {
      30 => 'Auto-update: every 30 minutes',
      180 => 'Auto-update: every 3 hours',
      360 => 'Auto-update: every 6 hours',
      720 => 'Auto-update: every 12 hours',
      1440 => 'Auto-update: once a day',
      _ => 'Auto-update: every hour',
    };
    return _t(ru, en);
  }

  String get autoUpdateNote => _t(
    'Обновляются только подписки со ссылкой — укажите её в разделе «Подписки».',
    'Only subscriptions with a link are updated — add one under Subscriptions.',
  );

  /// Inline auto-update status pieces (Settings row + dialog).
  String autoUpdateUpdatedAt(String time) =>
      _t('обновлено $time', 'updated $time');
  String autoUpdateCheckingAt(String time) =>
      _t('проверка $time', 'checking $time');
  String autoUpdateCheckedAt(String time) =>
      _t('проверено $time', 'checked $time');
  String get autoUpdateErrorShort => _t('ошибка', 'error');
  String get autoUpdateNever => _t('ещё не обновлялось', 'not yet updated');
  String get autoUpdateNotCheckedYet => _t('ещё не было', 'not yet');
  String get autoUpdateLastUpdateLabel =>
      _t('Последнее обновление подписки', 'Last subscription update');
  String get autoUpdateLastCheckLabel => _t('Последняя проверка', 'Last check');
  String get autoUpdateCheckNow => _t('Проверить сейчас', 'Check now');
  String get autoUpdateRunningLabel =>
      _t('Проверка подписок…', 'Checking subscriptions…');
  String get autoUpdateErrorLabel => _t('Ошибка обновления', 'Update error');
  String get autoUpdateManualOnlyNote => _t(
    'Периодическая проверка выключена — «Проверить сейчас» работает вручную.',
    'Periodic checks are off — “Check now” still works manually.',
  );

  String get profileSetUrl => _t('Указать ссылку', 'Set link');
  String get profileSetUrlDialogTitle =>
      _t('Ссылка на подписку', 'Subscription link');

  // -------------------------------------------------------------------------
  // Android: background operation, battery exemption, app picker wording

  String get batteryTitle =>
      _t('Фоновая работа приложения', 'Background app');
  String get batterySubtitleOn => _t(
    'Оптимизация батареи отключена — приложение работает в фоне',
    'Battery optimization is off — the app keeps running in the background',
  );
  String get batterySubtitleOff => _t(
    'Android может останавливать приложение в фоне. Отключите оптимизацию батареи.',
    'Android may stop the app in the background. Disable battery optimization.',
  );
  String get batteryEnable => _t('Разрешить', 'Allow');
  String get batteryOpenSettings => _t('Настройки', 'Settings');
  String get appPickerSearchHintAndroid =>
      _t('Поиск по названию или пакету', 'Search by name or package');
  String get appPickerLoadErrorAndroid => _t(
    'Не удалось получить список приложений Android.',
    'Could not load the Android application list.',
  );

  // -------------------------------------------------------------------------
  // Round 3: compact quick actions, minimalist passive traffic card

  // -------------------------------------------------------------------------
  // Android background reliability (universal: Xiaomi, Samsung, realme/OPPO,
  // OnePlus, other Android) and Always-on VPN

  String get androidBgBannerTitle => _t(
    'Приложение может отключаться в фоне',
    'The app may stop in the background',
  );
  String get androidBgBannerBody => _t(
    'Разрешите фон, уведомления и автозапуск',
    'Allow background, notifications and auto-start',
  );
  String get androidBgSetupAction => _t('Настроить', 'Set up');
  String get androidBgReady =>
      _t('Фоновая работа настроена', 'Background operation is set up');
  String get androidBgNotReady =>
      _t('Фоновая работа не настроена', 'Background operation is not set up');
  String get androidBgSetupIntro => _t(
    'Android может останавливать приложение в фоне. Разрешите фоновую активность, автозапуск и уведомления и отключите оптимизацию батареи.',
    'Android may stop the app in the background. Allow background activity, auto-start and notifications, and turn off battery optimization.',
  );
  String get androidBackgroundCheckTitle =>
      _t('Проверка фоновой работы', 'Background check');
  String androidBackgroundCheckBody(String issues) => _t(
    'Не настроено: $issues. Нажмите, чтобы открыть приложение и исправить.',
    'Not configured: $issues. Tap to open the app and fix.',
  );
  String get androidBatteryOptimization =>
      _t('Оптимизация батареи', 'Battery optimization');
  String get androidBatteryOptimizationHint => _t(
    'Без ограничений — приложение не будет останавливаться',
    'Unrestricted — the app will not be stopped',
  );
  String get androidNotifications => _t('Уведомления', 'Notifications');
  String get androidNotificationsHint => _t(
    'Нужны для работы приложения в фоне',
    'Required for the app to keep running in the background',
  );
  String get androidAppSettings => _t('Настройки приложения', 'App settings');
  String get androidAppSettingsHint => _t(
    'Батарея → «Без ограничений» (и фоновая активность, если есть)',
    'Battery → “Unrestricted” (and background activity, if present)',
  );
  String get androidAutoStart => _t(
    'Фоновая активность и автозапуск (разрешение системы)',
    'Background activity and auto-start (system permission)',
  );
  String get androidAutoStartShort =>
      _t('Автозапуск / фоновая активность', 'Auto-start / background activity');
  String get androidAutoStartHint => _t(
    'Откроется системный экран производителя',
    'Opens the manufacturer’s system screen',
  );
  String get androidAllow => _t('Разрешить', 'Allow');
  String get androidAllowed => _t('Разрешено', 'Allowed');
  String get androidNotAllowed => _t('Не разрешено', 'Not allowed');
  String get androidNotificationsAllowed => _t('Разрешены', 'Allowed');
  String get androidNotificationsDenied => _t('Запрещены', 'Blocked');
  String get androidDenied => _t('Запрещено', 'Blocked');
  String get androidOpen => _t('Открыть', 'Open');
  String get androidDone => _t('Готово', 'Done');
  String get androidGuideTitle => _t(
    'Где разрешить (зависит от производителя)',
    'Where to allow (depends on the manufacturer)',
  );
  String get androidGuideXiaomi => _t(
    'Xiaomi/Redmi/Poco (MIUI/HyperOS): Батарея → «Без ограничений» + «Автозапуск».',
    'Xiaomi/Redmi/Poco (MIUI/HyperOS): Battery → “Unrestricted” + “Autostart”.',
  );
  String get androidGuideSamsung => _t(
    'Samsung (One UI): Приложения → MA Proxy → Батарея → «Без ограничений» (и «Не выгружать»/фоновая активность, если есть).',
    'Samsung (One UI): Apps → MA Proxy → Battery → “Unrestricted” (and “Don’t put to sleep”/background activity, if present).',
  );
  String get androidGuideRealme => _t(
    'realme/OPPO/OnePlus: Батарея → «Без ограничений» + «Разрешить фоновую активность» + «Автозапуск».',
    'realme/OPPO/OnePlus: Battery → “Unrestricted” + “Allow background activity” + “Autostart”.',
  );
  String get androidGuideOther => _t(
    'Другие Android: «Без ограничений» + фоновая активность/автозапуск, если есть.',
    'Other Android: “Unrestricted” + background activity/auto-start, if present.',
  );
  String get androidBackgroundHintShort => _t(
    'Xiaomi, Samsung, realme/OPPO и др.: «Без ограничений» + фоновая активность/автозапуск',
    'Xiaomi, Samsung, realme/OPPO, etc.: “Unrestricted” + background activity/auto-start',
  );

  // Always-on VPN (Android system VPN settings; kill-switch is not supported).
  String get androidAlwaysOnTitle => 'Always-on VPN';
  String get androidAlwaysOnOn => _t('Включён', 'On');
  String get androidAlwaysOnOff => _t('Выключен', 'Off');
  String get androidAlwaysOnDesc => _t(
    'Система сама запускает MA Proxy при загрузке и смене сети. В настройках VPN выберите MA Proxy → Always-on VPN / «Постоянная VPN». Kill-switch («Блокировать соединения без VPN») не поддерживается.',
    'The system starts MA Proxy on boot and when the network changes. In VPN settings choose MA Proxy → Always-on VPN. Kill-switch (“Block connections without VPN”) is not supported.',
  );
  String get androidAlwaysOnNoteOn => _t(
    'Always-on включён. Android сам запускает VPN при загрузке и смене сети. Если нажать «Отключить» в MA Proxy, система может снова поднять VPN — это штатное поведение. Для полного отключения выключите Always-on в системных настройках VPN или используйте системное переключение.',
    'Always-on is on. Android starts the VPN at boot and when the network changes. Tapping Disconnect in MA Proxy may be undone by the system — that is expected. To disconnect fully, turn Always-on off in system VPN settings or use the system switch.',
  );
  String get androidAlwaysOnNoteOff => _t(
    'Always-on VPN — полезная функция Android 7.0+: система сама запускает VPN после загрузки и смены сети. Включить можно в настройках VPN → MA Proxy → Always-on VPN. На некоторых прошивках пункт называется иначе, скрыт или отсутствует.',
    'Always-on VPN is a useful Android 7.0+ feature: the system starts the VPN after boot and network changes. Enable it in VPN settings → MA Proxy → Always-on VPN. Some ROMs rename, hide or omit it.',
  );
  String get androidVpnSettings => _t('Настройки VPN', 'VPN settings');

  static String _ruPlural(int n, String one, String few, String many) {
    final n10 = n % 10;
    final n100 = n % 100;
    if (n10 == 1 && n100 != 11) return one;
    if (n10 >= 2 && n10 <= 4 && (n100 < 12 || n100 > 14)) return few;
    return many;
  }
}

class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({super.key, required this.l10n, required super.child});

  final L l10n;

  static L of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    return scope?.l10n ?? const L(AppLanguage.ru);
  }

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) =>
      oldWidget.l10n.language != l10n.language;
}

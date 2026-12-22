import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'windows_elevation.dart';

enum AutostartFailure { accessDenied, unknown }

/// Autostart is configured in two complementary ways:
///
/// 1. A Task Scheduler task at logon with the highest run level.  It starts
///    the app elevated without a UAC prompt and is written as XML so it can
///    run on battery power and is never stopped by the Task Scheduler's
///    default 72-hour execution limit.
/// 2. A `MA Proxy.lnk` shortcut in the user's Startup folder, carrying the
///    MAProxy.exe icon.  It makes the entry visible (and correctly branded) in
///    Windows' "Startup apps" / Task Manager list and asks Task Scheduler to
///    run the task.  If Task Scheduler is unavailable, the shortcut starts the
///    exe directly.  If both the logon trigger and the launcher fire, the
///    single-instance code in `main.dart` exits the duplicate quietly.
///
/// If Task Scheduler refuses the task (for example from a sandboxed folder),
/// the launcher starts the exe directly and the HKCU Run key is the last
/// resort.  Disabling autostart deletes the task, the launcher and the Run
/// value.
class WindowsAutostart {
  static const taskName = 'MA Proxy Autostart';
  static const runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const runValue = 'MA Proxy';
  static const startupFileName = 'MA Proxy.lnk';
  static const legacyStartupFileName = 'MA Proxy.cmd';
  static const startupApprovedKey =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder';

  static String? lastError;
  static AutostartFailure? lastFailure;
  static bool usedStartupEntry = false;
  static bool usedRunKey = false;
  static String? _lastOut;

  static String get _systemRoot =>
      Platform.environment['SystemRoot'] ?? r'C:\Windows';
  static String get _schtasks => '$_systemRoot\\System32\\schtasks.exe';
  static String get _reg => '$_systemRoot\\System32\\reg.exe';
  static String get _whoami => '$_systemRoot\\System32\\whoami.exe';
  static String get _powershell =>
      '$_systemRoot\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';

  static Future<bool> apply(bool enabled, String exePath) async {
    lastError = null;
    lastFailure = null;
    usedStartupEntry = false;
    usedRunKey = false;
    _lastOut = null;
    try {
      if (enabled) {
        if (await _taskMatches(exePath)) {
          // Already configured: never touch Task Scheduler or the Startup
          // folder when the app was started by that very task.  Just make
          // sure the visible launcher exists and the legacy Run value is gone.
          final launcherOk = await _writeStartupLauncher(exePath, viaTask: true);
          usedStartupEntry = launcherOk;
          await _deleteRunValue();
          return true;
        }

        final created = await _createTask(exePath);
        if (created.ok) {
          await _finishTaskSetup(exePath);
          return true;
        }
        if (created.denied && !WindowsElevation.hasSufficientIntegrity()) {
          // A sandboxed/restricted launch cannot write the task itself.  Ask
          // Windows to run the same schtasks command elevated once.  This is
          // the only path that can show a UAC prompt.
          final launched = await _tryElevatedTaskCreate(exePath);
          if (launched) {
            await _finishTaskSetup(exePath);
            return true;
          }
        }

        // Fallbacks that only need the user's own profile.
        if (await _writeStartupLauncher(exePath, viaTask: false)) {
          usedStartupEntry = true;
          await _deleteRunValue();
          return true;
        }
        if (await _addRunValue(exePath)) {
          usedRunKey = true;
          await _deleteStartupEntry();
          return true;
        }
        lastFailure = created.denied || !WindowsElevation.hasSufficientIntegrity()
            ? AutostartFailure.accessDenied
            : AutostartFailure.unknown;
        lastError = _lastOut;
        return false;
      }

      // Disable: remove every form.  Deleting entries that do not exist is
      // not an error.
      await _deleteTask();
      await _deleteStartupEntry();
      await _deleteRunValue();
      if (!await _taskExists()) return true;
      if (!WindowsElevation.hasSufficientIntegrity()) {
        final launched = WindowsElevation.runAs(
          _schtasks,
          parameters: '/Delete /TN "$taskName" /F',
          showCommand: 0,
        );
        if (launched) {
          for (var attempt = 0; attempt < 20; attempt++) {
            await Future<void>.delayed(const Duration(milliseconds: 300));
            if (!await _taskExists()) return true;
          }
        }
      }
      lastFailure = AutostartFailure.accessDenied;
      lastError = _lastOut;
      return false;
    } catch (error) {
      lastFailure = AutostartFailure.unknown;
      lastError = '$error';
      return false;
    }
  }

  /// Asks Task Scheduler to run the elevated logon task. Used by the
  /// non-elevated Startup-folder shortcut: the app manifest is asInvoker so
  /// Task Manager can show MAProxy.exe's name/icon, and the shortcut process
  /// delegates the actual elevated launch to the existing task.
  static Future<bool> runScheduledTask() async {
    final result = await _run(
      _schtasks,
      ['/Run', '/TN', taskName],
      timeout: const Duration(seconds: 10),
    );
    return result.exit == 0;
  }

  static Future<void> _finishTaskSetup(String exePath) async {
    final launcherOk = await _writeStartupLauncher(exePath, viaTask: true);
    usedStartupEntry = launcherOk;
    await _deleteRunValue();
  }

  // ---------------------------------------------------------------------------
  // Task Scheduler

  static Future<String> _currentUserId() async {
    final result = await _run(_whoami, ['/user', '/fo', 'csv', '/nh']);
    final match = RegExp(r'S-1-[0-9-]+').firstMatch(result.text);
    if (match != null) return match.group(0)!;
    final domain = Platform.environment['USERDOMAIN'] ?? '';
    final user = Platform.environment['USERNAME'] ?? '';
    if (domain.isNotEmpty && user.isNotEmpty) return '$domain\\$user';
    return user.isNotEmpty ? user : '${Platform.environment['COMPUTERNAME'] ?? ''}\\$user';
  }

  static String _xmlEscape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static Future<String> _taskXml(String exePath) async {
    final userId = await _currentUserId();
    final domain = Platform.environment['USERDOMAIN'] ?? '';
    final user = Platform.environment['USERNAME'] ?? '';
    final author = domain.isNotEmpty && user.isNotEmpty ? '$domain\\$user' : userId;
    final uid = _xmlEscape(userId);
    final command = _xmlEscape('"$exePath"');
    return '''<?xml version="1.0" encoding="UTF-8"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Date>2026-01-01T00:00:00</Date>
    <Author>${_xmlEscape(author)}</Author>
    <Description>MA Proxy autostart at logon (runs in the system tray and connects automatically).</Description>
    <URI>\\$taskName</URI>
  </RegistrationInfo>
  <Principals>
    <Principal id="Author">
      <UserId>$uid</UserId>
      <LogonType>InteractiveToken</LogonType>
      <RunLevel>HighestAvailable</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowHardTerminate>true</AllowHardTerminate>
    <StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>false</RunOnlyIfNetworkAvailable>
    <IdleSettings>
      <StopOnIdleEnd>false</StopOnIdleEnd>
      <RestartOnIdle>false</RestartOnIdle>
    </IdleSettings>
    <AllowStartOnDemand>true</AllowStartOnDemand>
    <Enabled>true</Enabled>
    <Hidden>false</Hidden>
    <RunOnlyIfIdle>false</RunOnlyIfIdle>
    <WakeToRun>false</WakeToRun>
    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>
    <Priority>7</Priority>
  </Settings>
  <Triggers>
    <LogonTrigger>
      <Enabled>true</Enabled>
      <UserId>$uid</UserId>
      <Delay>PT5S</Delay>
    </LogonTrigger>
  </Triggers>
  <Actions Context="Author">
    <Exec>
      <Command>$command</Command>
      <Arguments>--autostart</Arguments>
    </Exec>
  </Actions>
</Task>
''';
  }

  static Future<({bool ok, bool denied})> _createTask(String exePath) async {
    File? xmlFile;
    try {
      xmlFile = File(
        p.join(
          Directory.systemTemp.path,
          'ma_proxy_autostart_${DateTime.now().microsecondsSinceEpoch}.xml',
        ),
      );
      await _writeTaskXml(xmlFile, await _taskXml(exePath));
      final result = await _run(_schtasks, [
        '/Create',
        '/TN',
        taskName,
        '/XML',
        xmlFile.path,
        '/F',
      ]);
      if (result.exit == 0) {
        // Verify the task really matches before declaring success.
        if (await _taskMatches(exePath)) return (ok: true, denied: false);
        _lastOut = result.text.isNotEmpty ? result.text : 'task verification failed';
        return (ok: false, denied: false);
      }
      _lastOut = result.text;
      return (
        ok: false,
        denied: result.text.isNotEmpty
            ? _looksAccessDenied(result.text)
            : !WindowsElevation.hasSufficientIntegrity(),
      );
    } catch (error) {
      _lastOut = '$error';
      return (ok: false, denied: false);
    } finally {
      try {
        if (xmlFile != null && await xmlFile.exists()) await xmlFile.delete();
      } catch (_) {}
    }
  }

  static Future<bool> _tryElevatedTaskCreate(String exePath) async {
    File? xmlFile;
    try {
      xmlFile = File(
        p.join(
          Directory.systemTemp.path,
          'ma_proxy_autostart_${DateTime.now().microsecondsSinceEpoch}.xml',
        ),
      );
      await _writeTaskXml(xmlFile, await _taskXml(exePath));
      final launched = WindowsElevation.runAs(
        _schtasks,
        parameters: '/Create /TN "$taskName" /XML "${xmlFile.path}" /F',
        showCommand: 0,
      );
      if (!launched) return false;
      for (var attempt = 0; attempt < 25; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (await _taskMatches(exePath)) return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      try {
        if (xmlFile != null && await xmlFile.exists()) await xmlFile.delete();
      } catch (_) {}
    }
  }

  static Future<bool> _taskExists() async {
    final result = await _run(_schtasks, ['/Query', '/TN', taskName, '/FO', 'LIST']);
    return result.exit == 0;
  }

  /// schtasks /Create /XML only accepts a UTF-16LE file with a matching
  /// `encoding="UTF-16"` declaration; UTF-8 (with or without BOM) is rejected
  /// as malformed.
  static Future<void> _writeTaskXml(File file, String xml) async {
    final text = xml.replaceFirst('encoding="UTF-8"', 'encoding="UTF-16"');
    final bytes = <int>[0xFF, 0xFE];
    for (final unit in text.codeUnits) {
      bytes.add(unit & 0xFF);
      bytes.add((unit >> 8) & 0xFF);
    }
    await file.writeAsBytes(bytes, flush: true);
  }

  static Future<bool> _taskMatches(String exePath) async {
    final result = await _run(_schtasks, ['/Query', '/TN', taskName, '/XML']);
    if (result.exit != 0) return false;
    final xml = result.text
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    final expected = exePath.toLowerCase();
    return xml.contains('<RunLevel>HighestAvailable</RunLevel>') &&
        xml.contains('<LogonTrigger>') &&
        xml.contains('<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>') &&
        xml.contains('<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>') &&
        xml.contains('<ExecutionTimeLimit>PT0S</ExecutionTimeLimit>') &&
        xml.toLowerCase().contains(expected) &&
        xml.contains('<Arguments>--autostart</Arguments>');
  }

  static Future<void> _deleteTask() async {
    final result = await _run(_schtasks, ['/Delete', '/TN', taskName, '/F']);
    if (result.exit != 0 && result.text.isNotEmpty) _lastOut = result.text;
  }

  // ---------------------------------------------------------------------------
  // Startup folder launcher and HKCU Run key

  static File? _startupFileFor(String name) {
    final appData = Platform.environment['APPDATA'];
    if (appData == null || appData.isEmpty) return null;
    return File(
      p.join(
        appData,
        'Microsoft',
        'Windows',
        'Start Menu',
        'Programs',
        'Startup',
        name,
      ),
    );
  }

  static File? _startupFile() => _startupFileFor(startupFileName);

  static File? _legacyStartupFile() => _startupFileFor(legacyStartupFileName);

  static Future<bool> _writeStartupLauncher(
    String exePath, {
    required bool viaTask,
  }) async {
    File? script;
    try {
      final file = _startupFile();
      if (file == null) return false;
      await file.parent.create(recursive: true);
      // The shortcut must target MAProxy.exe itself: Task Manager displays the
      // target's name/icon, not the .lnk filename. A shortcut to schtasks.exe
      // therefore appeared as "schtasks" with a generic icon. The asInvoker
      // exe sees --autostart without elevation and delegates to the scheduled
      // task; the fallback shortcut passes --autostart-direct and self-elevates.
      script = File(
        p.join(
          Directory.systemTemp.path,
          'ma_proxy_shortcut_${DateTime.now().microsecondsSinceEpoch}.ps1',
        ),
      );
      await script.writeAsString(
        [
          r"$ErrorActionPreference = 'Stop'",
          r'$shell = New-Object -ComObject WScript.Shell',
          r'$shortcut = $shell.CreateShortcut($env:MA_PROXY_LNK)',
          r'$shortcut.TargetPath = $env:MA_PROXY_TARGET',
          r'$shortcut.Arguments = $env:MA_PROXY_ARGS',
          r'$shortcut.WorkingDirectory = $env:MA_PROXY_WORKDIR',
          r'$shortcut.IconLocation = $env:MA_PROXY_ICON',
          r'$shortcut.WindowStyle = [int]$env:MA_PROXY_WINDOWSTYLE',
          r"$shortcut.Description = 'MA Proxy'",
          r'$shortcut.Save()',
        ].join('\r\n'),
        flush: true,
      );
      final result = await _run(
        _powershell,
        [
          '-NoProfile',
          '-NonInteractive',
          '-ExecutionPolicy',
          'Bypass',
          '-File',
          script.path,
        ],
        environment: {
          'MA_PROXY_LNK': file.path,
          'MA_PROXY_TARGET': exePath,
          'MA_PROXY_ARGS': viaTask ? '--autostart' : '--autostart --autostart-direct',
          'MA_PROXY_WORKDIR': p.dirname(exePath),
          'MA_PROXY_ICON': '$exePath,0',
          'MA_PROXY_WINDOWSTYLE': '1',
        },
        timeout: const Duration(seconds: 20),
      );
      if (result.exit != 0 ||
          !await file.exists() ||
          await file.length() == 0) {
        _lastOut = result.text;
        return false;
      }
      // Migrate the old 1.2.x/1.3.0 Startup-folder .cmd launcher away.
      await _deleteLegacyStartupEntry();
      return true;
    } catch (error) {
      _lastOut = '$error';
      return false;
    } finally {
      try {
        if (script != null && await script.exists()) await script.delete();
      } catch (_) {}
    }
  }

  static Future<void> _deleteStartupApprovedValue(String name) async {
    try {
      await _run(_reg, ['delete', startupApprovedKey, '/v', name, '/f']);
    } catch (_) {}
  }

  static Future<void> _deleteLegacyStartupEntry() async {
    try {
      final file = _legacyStartupFile();
      if (file != null && await file.exists()) await file.delete();
    } catch (_) {}
    await _deleteStartupApprovedValue(legacyStartupFileName);
  }

  static Future<void> _deleteStartupEntry() async {
    try {
      final file = _startupFile();
      if (file != null && await file.exists()) await file.delete();
    } catch (_) {}
    await _deleteLegacyStartupEntry();
    await _deleteStartupApprovedValue(startupFileName);
  }

  static Future<bool> _addRunValue(String exePath) async {
    final result = await _run(_reg, [
      'add',
      runKey,
      '/v',
      runValue,
      '/t',
      'REG_SZ',
      '/d',
      '"$exePath" --autostart',
      '/f',
    ]);
    if (result.exit != 0) _lastOut = result.text;
    return result.exit == 0;
  }

  static Future<void> _deleteRunValue() async {
    try {
      await _run(_reg, ['delete', runKey, '/v', runValue, '/f']);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Process output

  static Future<({int exit, String text})> _run(
    String exe,
    List<String> args, {
    Map<String, String>? environment,
    Duration timeout = const Duration(seconds: 15),
  }
  ) async {
    try {
      final result = await Process.run(
        exe,
        args,
        runInShell: false,
        stdoutEncoding: null,
        stderrEncoding: null,
        environment: environment,
      ).timeout(timeout);
      final stdout = _decode(result.stdout);
      final stderr = _decode(result.stderr);
      final text = [
        if (stderr.trim().isNotEmpty) stderr.trim(),
        if (stdout.trim().isNotEmpty) stdout.trim(),
      ].join(' ');
      return (exit: result.exitCode, text: text);
    } catch (error) {
      return (exit: -1, text: '$error');
    }
  }

  /// Console tools such as schtasks and reg write in the OEM code page (866
  /// on a Russian Windows) when their output is redirected.  Decode UTF-8
  /// when it is valid, otherwise CP866.
  static String _decode(dynamic output) {
    if (output is! List<int> || output.isEmpty) return '';
    final bytes = output;
    try {
      return utf8.decode(bytes);
    } on FormatException {
      // Not UTF-8: fall through to the OEM code page.
    }
    final buffer = StringBuffer();
    for (final byte in bytes) {
      if (byte == 0x0D) continue;
      if (byte == 0x0A) {
        buffer.write('\n');
      } else if (byte < 0x80) {
        buffer.writeCharCode(byte);
      } else {
        buffer.write(_cp866High[byte - 0x80]);
      }
    }
    return buffer.toString();
  }

  static bool _looksAccessDenied(String text) {
    final value = text.toLowerCase();
    return value.contains('отказано в доступе') ||
        value.contains('access is denied') ||
        value.contains('access denied') ||
        value.contains('0x80070005');
  }
}

const _cp866High =
    '\u0410\u0411\u0412\u0413\u0414\u0415\u0416\u0417\u0418\u0419\u041A\u041B\u041C\u041D\u041E\u041F\u0420\u0421\u0422\u0423\u0424\u0425\u0426\u0427\u0428\u0429\u042A\u042B\u042C\u042D\u042E\u042F\u0430\u0431\u0432\u0433\u0434\u0435\u0436\u0437\u0438\u0439\u043A\u043B\u043C\u043D\u043E\u043F\u2591\u2592\u2593\u2502\u2524\u2561\u2562\u2556\u2555\u2563\u2551\u2557\u255D\u255C\u255B\u2510\u2514\u2534\u252C\u251C\u2500\u253C\u255E\u255F\u255A\u2554\u2569\u2566\u2560\u2550\u256C\u2567\u2568\u2564\u2565\u2559\u2558\u2552\u2553\u256B\u256A\u2518\u250C\u2588\u2584\u258C\u2590\u2580\u0440\u0441\u0442\u0443\u0444\u0445\u0446\u0447\u0448\u0449\u044A\u044B\u044C\u044D\u044E\u044F\u0401\u0451\u0404\u0454\u0407\u0457\u040E\u045E\u00B0\u2219\u00B7\u221A\u2116\u00A4\u25A0\u00A0';

import 'dart:convert';
import 'dart:io';

class AppChoice {
  const AppChoice({required this.name, required this.path});

  final String name;
  final String path;

  String get fileName {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/');
    return parts.isEmpty ? path : parts.last;
  }
}

class WindowsApps {
  static Future<List<AppChoice>> listInstalled() async {
    const script = r'''
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$paths = @("$env:APPDATA\Microsoft\Windows\Start Menu\Programs", "$env:ProgramData\Microsoft\Windows\Start Menu\Programs")
$shell = New-Object -ComObject WScript.Shell
$items = @()
foreach ($root in $paths) {
  Get-ChildItem -Path $root -Filter *.lnk -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
    $shortcut = $shell.CreateShortcut($_.FullName)
    if ($shortcut.TargetPath -and $shortcut.TargetPath.ToLower().EndsWith('.exe')) {
      $items += [PSCustomObject]@{ Name = $_.BaseName; Path = $shortcut.TargetPath }
    }
  }
}
$items | Sort-Object Name -Unique | ConvertTo-Json -Compress
''';
    return _runPowerShellList(script);
  }

  static Future<List<AppChoice>> listRunning() async {
    const script = r'''
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Get-Process | Where-Object { $_.Path -and $_.Path.ToLower().EndsWith('.exe') } |
  ForEach-Object {
    $name = $_.Description
    if (-not $name) { $name = $_.ProcessName }
    [PSCustomObject]@{ Name = $name; Path = $_.Path }
  } | Sort-Object Name -Unique | ConvertTo-Json -Compress
''';
    return _runPowerShellList(script);
  }

  static Future<List<AppChoice>> _runPowerShellList(String script) async {
    try {
      final result = await Process.run(
        'powershell.exe',
        ['-NoProfile', '-NonInteractive', '-WindowStyle', 'Hidden', '-Command', script],
        runInShell: false,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      ).timeout(const Duration(seconds: 15));
      if (result.exitCode != 0) return [];
      final text = result.stdout.toString().trim().replaceFirst('\uFEFF', '');
      if (text.isEmpty) return [];
      final decoded = jsonDecode(text);
      final list = decoded is List ? decoded : [decoded];
      final resultList = <AppChoice>[];
      final seen = <String>{};
      for (final item in list) {
        if (item is! Map) continue;
        final name = item['Name']?.toString().trim() ?? '';
        final path = item['Path']?.toString().trim() ?? '';
        if (path.isEmpty) continue;
        final key = path.toLowerCase();
        if (!seen.add(key)) continue;
        resultList.add(
          AppChoice(name: name.isEmpty ? path : name, path: path),
        );
      }
      resultList.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return resultList;
    } catch (_) {
      return [];
    }
  }
}

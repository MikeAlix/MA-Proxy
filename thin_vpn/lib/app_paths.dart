import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Filesystem layout of the portable Windows build.
///
/// Everything the app and the core write lives under `portable_data` next to
/// the executable, so the folder can be moved or copied as one unit.  Flutter's
/// own `data` directory (the AOT snapshot and assets) is next to the exe too,
/// which is why the writable directory has a different name.
///
/// On Android the same layout lives under the app's private support directory
/// (`getApplicationSupportDirectory`, i.e. `/data/user/0/com.maproxy.app/files`):
/// `portable_data/{profiles.json, settings.json, core/...}`. The in-process
/// Hiddify core uses `core/` as its base/working directory and `core/tmp` as
/// temp directory; `engineExe` is unused there.
class AppPaths {
  AppPaths._({
    required this.exeDir,
    required this.dataDir,
    required this.coreBaseDir,
    required this.coreTempDir,
  });

  final Directory exeDir;
  final Directory dataDir;
  final Directory coreBaseDir;
  final Directory coreTempDir;

  File get engineExe => File(p.join(exeDir.path, 'MAProxyCore.exe'));
  File get profilesFile => File(p.join(dataDir.path, 'profiles.json'));
  File get settingsFile => File(p.join(dataDir.path, 'settings.json'));
  File get lockFile => File(p.join(dataDir.path, 'app.lock'));
  File get coreLogFile => File(p.join(coreBaseDir.path, 'data', 'box.log'));

  static Future<AppPaths> resolve() async {
    return forDirectory(Directory(p.dirname(Platform.resolvedExecutable)));
  }

  /// Android layout: private app storage, no executable/portable folder.
  /// Uses the same `portable_data` sub-layout so profiles, settings and the
  /// core database map 1:1 to the Windows build.
  static Future<AppPaths> forAndroid() async {
    final support = await getApplicationSupportDirectory();
    final dataDir = Directory(p.join(support.path, 'portable_data'));
    final coreBaseDir = Directory(p.join(dataDir.path, 'core'));
    final coreTempDir = Directory(p.join(coreBaseDir.path, 'tmp'));
    final coreDataDir = Directory(p.join(coreBaseDir.path, 'data'));
    for (final dir in [dataDir, coreBaseDir, coreTempDir, coreDataDir]) {
      try {
        await dir.create(recursive: true);
      } catch (_) {
        // The core reports a real failure later with a clearer message.
      }
    }
    return AppPaths._(
      exeDir: support,
      dataDir: dataDir,
      coreBaseDir: coreBaseDir,
      coreTempDir: coreTempDir,
    );
  }

  /// Used by the Windows build with the real exe directory and by integration
  /// checks that start the core from the build output.
  static Future<AppPaths> forDirectory(Directory exeDir) async {
    final dataDir = Directory(p.join(exeDir.path, 'portable_data'));
    final coreBaseDir = Directory(p.join(dataDir.path, 'core'));
    final coreTempDir = Directory(p.join(coreBaseDir.path, 'tmp'));
    // Hiddify-core writes box.log into <base-dir>/data and does not create
    // that directory itself; on a clean portable install the first start
    // failed with "open .../core/data/box.log: The system cannot find the
    // path specified" until it exists.
    final coreDataDir = Directory(p.join(coreBaseDir.path, 'data'));
    for (final dir in [dataDir, coreBaseDir, coreTempDir, coreDataDir]) {
      await dir.create(recursive: true);
    }
    return AppPaths._(
      exeDir: exeDir,
      dataDir: dataDir,
      coreBaseDir: coreBaseDir,
      coreTempDir: coreTempDir,
    );
  }
}

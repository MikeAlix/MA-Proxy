import 'dart:io';

import '../app_paths.dart';
import '../l10n.dart';
import 'core_contract.dart';
import 'hiddify/hiddify_android_core.dart';
import 'hiddify/hiddify_desktop_core.dart';

/// Single place that decides which core implementation MA Proxy uses.
///
/// Switching cores (for a test, a build flag or a future preference) means
/// changing this factory, not the UI or AppController.
CoreBackend createCoreBackend(AppPaths paths, {L Function()? l10n}) {
  if (Platform.isAndroid) return HiddifyAndroidCore(paths, l10n: l10n);
  return HiddifyDesktopCore(paths, l10n: l10n);
}

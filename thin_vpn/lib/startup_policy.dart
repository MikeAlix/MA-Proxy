import 'models.dart';

/// Decides whether a Windows logon launch should connect automatically.
///
/// Only launches started through MA Proxy's own `--autostart` entry are
/// eligible.  A manual launch never auto-connects, and a logon launch stays
/// idle in the tray when autostart has been disabled or no active subscription
/// contains usable servers.
bool shouldAutoConnectAtWindowsStartup({
  required bool launchedByAutostart,
  required bool isWindows,
  required bool autoStartEnabled,
  required Iterable<VpnProfile> activeProfiles,
}) {
  if (!isWindows || !launchedByAutostart || !autoStartEnabled) return false;
  return activeProfiles.any(
    (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
  );
}

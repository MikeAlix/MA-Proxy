import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

typedef _IsUserAnAdminNative = Int32 Function();
typedef _IsUserAnAdminDart = int Function();
typedef _ShellExecuteNative = IntPtr Function(
  IntPtr hwnd,
  Pointer<Utf16> operation,
  Pointer<Utf16> file,
  Pointer<Utf16> parameters,
  Pointer<Utf16> directory,
  Int32 showCommand,
);
typedef _ShellExecuteDart = int Function(
  int hwnd,
  Pointer<Utf16> operation,
  Pointer<Utf16> file,
  Pointer<Utf16> parameters,
  Pointer<Utf16> directory,
  int showCommand,
);
typedef _OpenProcessTokenNative = Int32 Function(
  IntPtr process,
  Uint32 desiredAccess,
  Pointer<IntPtr> token,
);
typedef _OpenProcessTokenDart = int Function(
  int process,
  int desiredAccess,
  Pointer<IntPtr> token,
);
typedef _GetTokenInformationNative = Int32 Function(
  IntPtr token,
  Int32 informationClass,
  Pointer<Void> information,
  Uint32 length,
  Pointer<Uint32> returnLength,
);
typedef _GetTokenInformationDart = int Function(
  int token,
  int informationClass,
  Pointer<Void> information,
  int length,
  Pointer<Uint32> returnLength,
);
typedef _GetCurrentProcessNative = IntPtr Function();
typedef _GetCurrentProcessDart = int Function();
typedef _CloseHandleNative = Int32 Function(IntPtr handle);
typedef _CloseHandleDart = int Function(int handle);

class WindowsElevation {
  /// The app requests administrator rights through its manifest, so Windows
  /// handles UAC once on a manual start, and the autostart task is created
  /// with the highest run level.  This check and the relaunch below are a
  /// safety net for the rare case that the process starts with a restricted
  /// token (for example when launched from a sandboxed folder).
  static bool isElevated() {
    try {
      final shell32 = DynamicLibrary.open('shell32.dll');
      final isAdmin = shell32.lookupFunction<_IsUserAnAdminNative, _IsUserAnAdminDart>(
        'IsUserAnAdmin',
      );
      return isAdmin() != 0;
    } catch (_) {
      // If the check cannot be made, assume the user started the app with the
      // rights it needs instead of entering a relaunch loop.
      return true;
    }
  }

  /// The integrity RID of the current process token: 0x1000 low, 0x2000
  /// medium, 0x3000 high.  Returns null when it cannot be read.
  static int? currentIntegrityRid() {
    try {
      final advapi32 = DynamicLibrary.open('advapi32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final getCurrentProcess =
          kernel32.lookupFunction<_GetCurrentProcessNative, _GetCurrentProcessDart>(
        'GetCurrentProcess',
      );
      final openProcessToken =
          advapi32.lookupFunction<_OpenProcessTokenNative, _OpenProcessTokenDart>(
        'OpenProcessToken',
      );
      final getTokenInformation = advapi32
          .lookupFunction<_GetTokenInformationNative, _GetTokenInformationDart>(
        'GetTokenInformation',
      );
      final closeHandle =
          kernel32.lookupFunction<_CloseHandleNative, _CloseHandleDart>('CloseHandle');

      const tokenQuery = 0x0008;
      const tokenIntegrityLevel = 25;
      final token = calloc<IntPtr>();
      final length = calloc<Uint32>();
      try {
        if (openProcessToken(getCurrentProcess(), tokenQuery, token) == 0) {
          return null;
        }
        getTokenInformation(token.value, tokenIntegrityLevel, nullptr, 0, length);
        if (length.value == 0) return null;
        final buffer = calloc<Uint8>(length.value);
        try {
          if (getTokenInformation(
                token.value,
                tokenIntegrityLevel,
                buffer.cast<Void>(),
                length.value,
                length,
              ) ==
              0) {
            return null;
          }
          // TOKEN_MANDATORY_LABEL { SID_AND_ATTRIBUTES Label; } — the first
          // pointer-sized field is the SID.
          final sid = buffer.cast<IntPtr>().value;
          if (sid == 0) return null;
          final sidBytes = Pointer<Uint8>.fromAddress(sid);
          final subAuthorityCount = sidBytes[1];
          if (subAuthorityCount == 0) return null;
          final ridOffset = 8 + (subAuthorityCount - 1) * 4;
          final ridBytes = Pointer<Uint8>.fromAddress(sid + ridOffset);
          final rid = ridBytes[0] |
              (ridBytes[1] << 8) |
              (ridBytes[2] << 16) |
              (ridBytes[3] << 24);
          return rid;
        } finally {
          calloc.free(buffer);
        }
      } finally {
        if (token.value != 0) closeHandle(token.value);
        calloc.free(token);
        calloc.free(length);
      }
    } catch (_) {
      return null;
    }
  }

  /// True when the process runs at medium integrity or higher.  A sandboxed
  /// low-integrity process cannot write to Task Scheduler, the Startup folder
  /// or HKCU, and cannot open TUN.
  static bool hasSufficientIntegrity() {
    final rid = currentIntegrityRid();
    if (rid == null) return isElevated();
    return rid >= 0x2000;
  }

  /// Runs [file] through ShellExecuteW with the "runas" verb.
  ///
  /// When UAC is enabled Windows shows one consent prompt; when it is disabled
  /// the process simply starts with the elevated token.  Returns true when
  /// ShellExecute accepted the request (the value is greater than 32).
  static bool runAs(
    String file, {
    String? parameters,
    String? directory,
    int showCommand = 0,
  }) {
    try {
      final shell32 = DynamicLibrary.open('shell32.dll');
      final shellExecute = shell32.lookupFunction<_ShellExecuteNative, _ShellExecuteDart>(
        'ShellExecuteW',
      );
      final operation = 'runas'.toNativeUtf16();
      final fileNative = file.toNativeUtf16();
      final parametersNative = (parameters ?? '').toNativeUtf16();
      final directoryNative = (directory ?? '').toNativeUtf16();
      try {
        final result = shellExecute(
          0,
          operation,
          fileNative,
          parametersNative,
          directoryNative,
          showCommand,
        );
        return result > 32;
      } finally {
        malloc.free(operation);
        malloc.free(fileNative);
        malloc.free(parametersNative);
        malloc.free(directoryNative);
      }
    } catch (_) {
      return false;
    }
  }

  static Future<bool> relaunchElevated(List<String> args) async {
    return runAs(
      Platform.resolvedExecutable,
      parameters: args.map(_quoteArgument).join(' '),
      directory: p.dirname(Platform.resolvedExecutable),
      showCommand: 1,
    );
  }

  static String _quoteArgument(String value) {
    if (value.isEmpty) return '""';
    if (!value.contains(' ') && !value.contains('\t') && !value.contains('"')) {
      return value;
    }
    return '"${value.replaceAll('"', r'\"')}"';
  }
}

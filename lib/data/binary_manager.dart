import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'taskwarrior_binary_runner.dart';

// Bump this constant when the bundled Android binaries are updated.
const _bundledVersion = '3.4.2-2';
const _versionKey = 'task_binary_version';

// Shared libraries extracted from Termux packages alongside the task binary.
// Without these the dynamic linker will refuse to load task on a stock Android.
const _sharedLibs = [
  'libc++_shared.so',
  'libandroid-glob.so',
  'libandroid-posix-semaphore.so',
  'libgnutls.so',
  'libgnutls-dane.so',
  'libgnutlsxx.so',
  'libgmp.so',
  'libgmpxx.so',
  'libnettle.so.8.11',
  'libhogweed.so.6.11',
  'libidn2.so',
  'libunbound.so',
  'libunistring.so',
  'libuuid.so',
];

class BinaryManager {
  BinaryManager._();

  static String? _binaryPath;
  static String? _libDir;

  static String get binaryPath {
    assert(_binaryPath != null, 'BinaryManager.initialize() not called');
    return _binaryPath!;
  }

  /// Empty string on Linux (system libraries used; no LD_LIBRARY_PATH needed).
  static String get libDir {
    assert(_libDir != null, 'BinaryManager.initialize() not called');
    return _libDir!;
  }

  static Future<void> initialize() async {
    // Browser has no subprocess support — skip entirely.
    if (kIsWeb) {
      _binaryPath = '';
      _libDir = '';
      return;
    }

    if (Platform.isLinux) {
      await _initializeLinux();
      return;
    }

    // Android: extract the correct ABI binary + shared libs on first launch.
    await _initializeAndroid();
  }

  // ── Linux ──────────────────────────────────────────────────────────────────

  static Future<void> _initializeLinux() async {
    final which = await Process.run('which', ['task']);
    if (which.exitCode != 0) {
      throw const TaskwarriorException(
        'task binary not found on Linux. '
        'Install it with: sudo dnf install task  (or apt install taskwarrior)',
        1,
      );
    }
    _binaryPath = (which.stdout as String).trim();
    _libDir = ''; // System libraries — no LD_LIBRARY_PATH override needed.
  }

  // ── Android ────────────────────────────────────────────────────────────────

  static Future<void> _initializeAndroid() async {
    final supportDir = await getApplicationSupportDirectory();
    final binDir = Directory('${supportDir.path}/bin');
    final libDirectory = Directory('${supportDir.path}/lib');

    await binDir.create(recursive: true);
    await libDirectory.create(recursive: true);

    _binaryPath = '${binDir.path}/task';
    _libDir = libDirectory.path;

    final prefs = await SharedPreferences.getInstance();
    final installedVersion = prefs.getString(_versionKey);
    final alreadyInstalled =
        installedVersion == _bundledVersion && File(_binaryPath!).existsSync();

    if (alreadyInstalled) return;

    final abi = await _detectAbi();
    await _extractAll(abi, binDir.path, libDirectory.path);
    await Process.run('chmod', ['755', _binaryPath!]);
    await prefs.setString(_versionKey, _bundledVersion);
  }

  static Future<String> _detectAbi() async {
    try {
      const channel = MethodChannel('com.clobrano.wui_android/device_info');
      final abi = await channel.invokeMethod<String>('getPrimaryAbi');
      if (abi != null && abi.startsWith('arm64')) return 'arm64-v8a';
    } catch (_) {
      // Fall through to arm64 default; the binary will surface a clearer error.
    }
    return 'arm64-v8a';
  }

  static Future<void> _extractAll(
    String abi,
    String binPath,
    String libPath,
  ) async {
    await _extractAsset('assets/binaries/$abi/task', '$binPath/task');

    for (final lib in _sharedLibs) {
      try {
        await _extractAsset('assets/binaries/$abi/$lib', '$libPath/$lib');
      } catch (_) {
        // Skip libs absent from a particular build variant.
      }
    }
  }

  static Future<void> _extractAsset(String assetKey, String destPath) async {
    final byteData = await rootBundle.load(assetKey);
    final bytes = byteData.buffer.asUint8List();
    await File(destPath).writeAsBytes(bytes, flush: true);
  }

  static Future<bool> isUpToDate() async {
    if (kIsWeb || Platform.isLinux) return true;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_versionKey) == _bundledVersion;
  }
}

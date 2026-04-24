import 'dart:io';

class TaskwarriorException implements Exception {
  final String message;
  final int exitCode;

  const TaskwarriorException(this.message, this.exitCode);

  @override
  String toString() => 'TaskwarriorException(exit $exitCode): $message';
}

class TaskwarriorBinaryRunner {
  final String binaryPath;
  final String libDir;

  const TaskwarriorBinaryRunner({
    required this.binaryPath,
    required this.libDir,
  });

  Future<ProcessResult> run(
    List<String> args, {
    required String dataDir,
    required String taskrcPath,
    required String homeDir,
  }) async {
    // Inherit the current process environment so system defaults (HOME, locale,
    // PATH, etc.) are preserved. Only layer explicit overrides on top so that
    // an empty value means "leave the system default alone" — this lets the
    // user's own .taskrc and data.location work without interference.
    final env = Map<String, String>.from(Platform.environment);
    env['TERM'] = 'dumb';
    if (homeDir.isNotEmpty) env['HOME'] = homeDir;
    if (taskrcPath.isNotEmpty) env['TASKRC'] = taskrcPath;
    if (dataDir.isNotEmpty) env['TASKDATA'] = dataDir;
    // Only set LD_LIBRARY_PATH on Android where bundled .so files live in
    // a private directory. On Linux the system linker handles this itself.
    if (libDir.isNotEmpty) env['LD_LIBRARY_PATH'] = libDir;

    final result = await Process.run(
      binaryPath,
      args,
      environment: env,
      runInShell: false,
    );

    // Exit code 1 can mean "no tasks matched" in some task commands — not an error.
    // Exit code >= 2 is a genuine error.
    if (result.exitCode >= 2) {
      final stderr = (result.stderr as String).trim();
      throw TaskwarriorException(
        stderr.isEmpty ? 'task exited with code ${result.exitCode}' : stderr,
        result.exitCode,
      );
    }

    return result;
  }
}

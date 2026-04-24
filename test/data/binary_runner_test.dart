import 'package:flutter_test/flutter_test.dart';
import 'package:wui_android/data/taskwarrior_binary_runner.dart';

// These tests run on the host (Linux) using the system `task` binary if
// available. On-device integration tests against the bundled binary are
// handled separately in integration_test/.
void main() {
  group('TaskwarriorBinaryRunner', () {
    test('TaskwarriorException carries exit code and message', () {
      const ex = TaskwarriorException('something went wrong', 2);
      expect(ex.exitCode, 2);
      expect(ex.message, 'something went wrong');
      expect(ex.toString(), contains('exit 2'));
    });

    test('TaskwarriorBinaryRunner stores binaryPath and libDir', () {
      const runner = TaskwarriorBinaryRunner(
        binaryPath: '/tmp/task',
        libDir: '/tmp/lib',
      );
      expect(runner.binaryPath, '/tmp/task');
      expect(runner.libDir, '/tmp/lib');
    });
  });
}

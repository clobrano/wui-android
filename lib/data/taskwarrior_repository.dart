import 'dart:convert';
import '../domain/task.dart';
import 'task_repository.dart';
import 'taskwarrior_binary_runner.dart';

class TaskwarriorRepository implements TaskRepository {
  final TaskwarriorBinaryRunner _runner;
  final String dataDir;
  final String taskrcPath;
  final String homeDir;

  const TaskwarriorRepository({
    required TaskwarriorBinaryRunner runner,
    required this.dataDir,
    required this.taskrcPath,
    required this.homeDir,
  }) : _runner = runner;

  // ── Helpers ──────────────────────────────────────────────────────────────

  Future<void> _run(List<String> args) async {
    await _runner.run(
      args,
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: homeDir,
    );
  }

  Future<String> _stdout(List<String> args) async {
    final result = await _runner.run(
      args,
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: homeDir,
    );
    return result.stdout as String;
  }

  /// Splits a filter/args string into individual tokens, respecting
  /// single-quoted values (e.g. description:'buy milk').
  static List<String> _split(String s) {
    final tokens = <String>[];
    final buf = StringBuffer();
    var inQuote = false;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == "'" && !inQuote) {
        inQuote = true;
      } else if (c == "'" && inQuote) {
        inQuote = false;
      } else if (c == ' ' && !inQuote) {
        if (buf.isNotEmpty) {
          tokens.add(buf.toString());
          buf.clear();
        }
      } else {
        buf.write(c);
      }
    }
    if (buf.isNotEmpty) tokens.add(buf.toString());
    return tokens;
  }

  // ── TaskRepository ────────────────────────────────────────────────────────

  @override
  Future<List<Task>> getTasks([String filter = '']) async {
    final args = [
      ...(_split(filter)),
      'export',
    ];

    final result = await _runner.run(
      args,
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: homeDir,
    );

    final raw = (result.stdout as String).trim();
    if (raw.isEmpty || raw == '[]') return [];

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> addTask(String args) => _run(['add', ..._split(args)]);

  @override
  Future<void> addTaskAnnotated(String args, String annotation) async {
    final result = await _runner.run(
      ['add', ..._split(args)],
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: homeDir,
    );
    final output = result.stdout as String;
    final match = RegExp(r'Created task (\d+)').firstMatch(output);
    if (match != null) {
      await _run([match.group(1)!, 'annotate', 'rc.confirmation=off', annotation]);
    }
  }

  @override
  Future<void> modifyTask(String uuid, String args) =>
      _run([uuid, 'modify', ..._split(args)]);

  @override
  Future<void> doneTask(String uuid) => _run([uuid, 'done']);

  @override
  Future<void> deleteTask(String uuid) =>
      _run([uuid, 'delete', 'rc.confirmation=off']);

  @override
  Future<void> annotateTask(String uuid, String text) =>
      _run([uuid, 'annotate', text]);

  @override
  Future<void> startTask(String uuid) => _run([uuid, 'start']);

  @override
  Future<void> stopTask(String uuid) => _run([uuid, 'stop']);

  @override
  Future<void> undoLast() => _run(['undo', 'rc.confirmation=off']);

  @override
  Future<List<String>> getProjects() async {
    final out = await _stdout(['_projects']);
    return out
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  @override
  Future<List<String>> getTags() async {
    final out = await _stdout(['_tags']);
    return out
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  @override
  Future<Map<String, String>> getUdas() async {
    final out = await _stdout(['_udas']);
    final udas = <String, String>{};
    // Each line is a UDA name; blank lines separate entries.
    for (final line in out.split('\n')) {
      final name = line.trim();
      if (name.isNotEmpty && !name.contains('.')) {
        udas[name] = name; // default label = name; refined in detail view
      }
    }
    return udas;
  }

  @override
  Future<String> getVersion() => _stdout(['--version']);

  @override
  Future<void> denotateAnnotation(String uuid, String text) =>
      _run([uuid, 'denotate', 'rc.confirmation=off', text]);

  @override
  Future<String> exportJson([String filter = '']) =>
      _stdout([..._split(filter), 'export']);

  @override
  Future<String> sync({String server = '', String credentials = ''}) async {
    final args = [
      if (server.isNotEmpty) 'rc.taskd.server=$server',
      if (credentials.isNotEmpty) 'rc.taskd.credentials=$credentials',
      'sync',
    ];
    final result = await _runner.run(
      args,
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: homeDir,
    );
    final out = (result.stdout as String).trim();
    final err = (result.stderr as String).trim();
    return [out, err].where((s) => s.isNotEmpty).join('\n');
  }
}

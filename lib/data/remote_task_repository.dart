import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../domain/task.dart';
import 'task_repository.dart';

const _timeout = Duration(seconds: 10);

class RemoteTaskRepository implements TaskRepository {
  final String baseUrl; // e.g. http://192.168.1.10:7007/api/v1
  final http.Client _client;

  RemoteTaskRepository({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<http.Response> _get(Uri uri) =>
      _client.get(uri).timeout(_timeout, onTimeout: () => _timedOut(uri));

  Future<http.Response> _post(Uri uri, {Object? body}) =>
      _client.post(uri, headers: _json, body: body == null ? null : jsonEncode(body))
          .timeout(_timeout, onTimeout: () => _timedOut(uri));

  Future<http.Response> _put(Uri uri, {required Object body}) =>
      _client.put(uri, headers: _json, body: jsonEncode(body))
          .timeout(_timeout, onTimeout: () => _timedOut(uri));

  Future<http.Response> _delete(Uri uri) =>
      _client.delete(uri).timeout(_timeout, onTimeout: () => _timedOut(uri));

  static const _json = {'Content-Type': 'application/json'};

  http.Response _timedOut(Uri uri) {
    debugPrint('[RemoteTaskRepository] timeout: $uri');
    throw TimeoutException('Request to $uri timed out after ${_timeout.inSeconds}s');
  }

  void _check(http.Response resp, Uri uri) {
    if (resp.statusCode < 400) return;
    String message;
    try {
      message = (jsonDecode(resp.body) as Map<String, dynamic>)['error'] as String? ?? resp.body;
    } catch (_) {
      message = resp.body;
    }
    debugPrint('[RemoteTaskRepository] ${resp.statusCode} $uri — $message');
    throw Exception('wui ${resp.statusCode}: $message');
  }

  // ── TaskRepository ────────────────────────────────────────────────────────

  @override
  Future<List<Task>> getTasks([String filter = '']) async {
    final uri = Uri.parse('$baseUrl/tasks').replace(
      queryParameters: filter.isNotEmpty ? {'filter': filter} : null,
    );
    debugPrint('[RemoteTaskRepository] GET $uri');
    final resp = await _get(uri);
    _check(resp, uri);
    debugPrint('[RemoteTaskRepository] ${resp.statusCode} — ${resp.body.length} bytes');
    final list = (jsonDecode(resp.body) as List<dynamic>)
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();
    debugPrint('[RemoteTaskRepository] parsed ${list.length} tasks');
    return list;
  }

  @override
  Future<void> addTask(String args) async {
    final uri = Uri.parse('$baseUrl/tasks');
    final resp = await _post(uri, body: {'description': args});
    _check(resp, uri);
  }

  @override
  Future<void> addTaskAnnotated(String args, String annotation) async {
    final uri = Uri.parse('$baseUrl/tasks');
    final resp = await _post(uri, body: {'description': args});
    _check(resp, uri);
    final uuid = (jsonDecode(resp.body) as Map<String, dynamic>)['uuid'] as String;
    await annotateTask(uuid, annotation);
  }

  @override
  Future<void> modifyTask(String uuid, String args) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid');
    final resp = await _put(uri, body: {'modifications': args});
    _check(resp, uri);
  }

  @override
  Future<void> doneTask(String uuid) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid/done');
    final resp = await _post(uri);
    _check(resp, uri);
  }

  @override
  Future<void> deleteTask(String uuid) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid');
    final resp = await _delete(uri);
    _check(resp, uri);
  }

  @override
  Future<void> annotateTask(String uuid, String text) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid/annotate');
    final resp = await _post(uri, body: {'text': text});
    _check(resp, uri);
  }

  @override
  Future<void> denotateAnnotation(String uuid, String text) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid/annotate');
    final req = http.Request('DELETE', uri);
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode({'description': text});
    final streamed = await _client.send(req)
        .timeout(_timeout, onTimeout: () => _timedOut(uri) as Never);
    if (streamed.statusCode >= 400) {
      final body = await streamed.stream.bytesToString();
      String message;
      try {
        message = (jsonDecode(body) as Map<String, dynamic>)['error'] as String? ?? body;
      } catch (_) {
        message = body;
      }
      debugPrint('[RemoteTaskRepository] ${streamed.statusCode} $uri — $message');
      throw Exception('wui ${streamed.statusCode}: $message');
    }
  }

  @override
  Future<void> startTask(String uuid) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid/start');
    final resp = await _post(uri);
    _check(resp, uri);
  }

  @override
  Future<void> stopTask(String uuid) async {
    final uri = Uri.parse('$baseUrl/tasks/$uuid/stop');
    final resp = await _post(uri);
    _check(resp, uri);
  }

  @override
  Future<void> undoLast() async {
    final uri = Uri.parse('$baseUrl/undo');
    final resp = await _post(uri);
    _check(resp, uri);
  }

  @override
  Future<List<String>> getProjects() async {
    final uri = Uri.parse('$baseUrl/projects');
    final resp = await _get(uri);
    _check(resp, uri);
    return (jsonDecode(resp.body) as List<dynamic>)
        .map((e) => (e as Map<String, dynamic>)['name'] as String)
        .toList();
  }

  @override
  Future<List<String>> getTags() async {
    final uri = Uri.parse('$baseUrl/tags');
    final resp = await _get(uri);
    _check(resp, uri);
    return (jsonDecode(resp.body) as List<dynamic>).cast<String>();
  }

  @override
  Future<Map<String, String>> getUdas() async {
    final uri = Uri.parse('$baseUrl/udas');
    final resp = await _get(uri);
    _check(resp, uri);
    final names = (jsonDecode(resp.body) as List<dynamic>).cast<String>();
    return {for (final n in names) n: n};
  }

  @override
  Future<String> getVersion() async {
    final uri = Uri.parse('$baseUrl/version');
    final resp = await _get(uri);
    _check(resp, uri);
    return (jsonDecode(resp.body) as Map<String, dynamic>)['task_version'] as String? ?? '';
  }

  @override
  Future<String> exportJson([String filter = '']) async {
    final uri = Uri.parse('$baseUrl/tasks').replace(
      queryParameters: filter.isNotEmpty ? {'filter': filter} : null,
    );
    final resp = await _get(uri);
    _check(resp, uri);
    return resp.body;
  }

  @override
  Future<String> sync({String server = '', String credentials = ''}) async {
    final uri = Uri.parse('$baseUrl/sync');
    final resp = await _post(uri);
    _check(resp, uri);
    try {
      return (jsonDecode(resp.body) as Map<String, dynamic>)['output'] as String? ?? 'Sync complete.';
    } catch (_) {
      return resp.body.isNotEmpty ? resp.body : 'Sync complete.';
    }
  }
}

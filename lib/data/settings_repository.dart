import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/binary_manager.dart';
import '../domain/app_settings.dart';
import '../domain/tab_definition.dart';

const _settingsKey = 'app_settings_v1';
const _filterHistoryKey = 'filter_history';
const _filterHistoryMax = 20;
const _defaultColumns = ['id', 'description', 'project', 'priority', 'due'];

class SettingsRepository {
  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_settingsKey);
    if (json != null) {
      try {
        return AppSettings.fromJsonString(json);
      } catch (e, st) {
        debugPrint('[WUI] Settings load failed, using defaults: $e\n$st');
      }
    }
    return _buildDefaults();
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, settings.toJsonString());
  }

  Future<List<String>> loadFilterHistory() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_filterHistoryKey) ?? [];
  }

  Future<void> addFilterHistory(String filter) async {
    if (filter.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final history = List<String>.from(
        prefs.getStringList(_filterHistoryKey) ?? []);
    history.remove(filter);
    history.insert(0, filter);
    if (history.length > _filterHistoryMax) history.removeLast();
    await prefs.setStringList(_filterHistoryKey, history);
  }

  /// Creates a minimal .taskrc on Android if one doesn't already exist.
  /// Called once at startup so Taskwarrior doesn't prompt about missing config.
  Future<void> ensureDefaultTaskrc() async {
    if (kIsWeb || !Platform.isAndroid) return;
    final supportDir = await getApplicationSupportDirectory();
    final dataDir = '${supportDir.path}/taskdata';
    final taskrcPath = '$dataDir/.taskrc';
    final file = File(taskrcPath);
    if (!file.existsSync()) {
      await Directory(dataDir).create(recursive: true);
      await file.writeAsString(
        'data.location=$dataDir\n'
        'confirmation=no\n'
        'color=off\n',
      );
    }
  }

  Future<AppSettings> _buildDefaults() async {
    final String home;
    final String dataDir;
    final String taskrcPath;

    if (kIsWeb) {
      home = '/tmp';
      dataDir = '/tmp/.task';
      taskrcPath = '/tmp/.taskrc';
    } else if (Platform.isLinux) {
      home = '';       // inherited from process environment
      dataDir = '';    // let data.location in .taskrc control this
      taskrcPath = ''; // use Taskwarrior's own default (~/.taskrc)
    } else {
      // Android
      final supportDir = await getApplicationSupportDirectory();
      home = supportDir.path;
      dataDir = '${supportDir.path}/taskdata';
      taskrcPath = '${supportDir.path}/taskdata/.taskrc';
    }

    return AppSettings(
      binaryPath: kIsWeb ? '' : BinaryManager.binaryPath,
      dataDir: dataDir,
      taskrcPath: taskrcPath,
      homeDir: home,
      tabs: List.from(TabDefinition.defaults),
      columns: _defaultColumns,
      relativeDates: true,
    );
  }
}

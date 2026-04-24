import 'dart:convert';
import 'tab_definition.dart';

const _defaultColumns = ['id', 'description', 'project', 'priority', 'due'];

class AppSettings {
  final String binaryPath;
  final String dataDir;
  final String taskrcPath;
  final String homeDir;
  final List<TabDefinition> customTabs;
  final List<String> columns;
  final bool relativeDates;
  final String taskdServer;
  final String taskdCredentials;
  /// One of 'system', 'light', 'dark'
  final String themeMode;

  const AppSettings({
    required this.binaryPath,
    required this.dataDir,
    required this.taskrcPath,
    required this.homeDir,
    required this.customTabs,
    required this.columns,
    required this.relativeDates,
    this.taskdServer = '',
    this.taskdCredentials = '',
    this.themeMode = 'system',
  });

  AppSettings copyWith({
    String? binaryPath,
    String? dataDir,
    String? taskrcPath,
    String? homeDir,
    List<TabDefinition>? customTabs,
    List<String>? columns,
    bool? relativeDates,
    String? taskdServer,
    String? taskdCredentials,
    String? themeMode,
  }) =>
      AppSettings(
        binaryPath: binaryPath ?? this.binaryPath,
        dataDir: dataDir ?? this.dataDir,
        taskrcPath: taskrcPath ?? this.taskrcPath,
        homeDir: homeDir ?? this.homeDir,
        customTabs: customTabs ?? this.customTabs,
        columns: columns ?? this.columns,
        relativeDates: relativeDates ?? this.relativeDates,
        taskdServer: taskdServer ?? this.taskdServer,
        taskdCredentials: taskdCredentials ?? this.taskdCredentials,
        themeMode: themeMode ?? this.themeMode,
      );

  Map<String, dynamic> toJson() => {
        'binaryPath': binaryPath,
        'dataDir': dataDir,
        'taskrcPath': taskrcPath,
        'homeDir': homeDir,
        'customTabs': customTabs.map((t) => t.toJson()).toList(),
        'columns': columns,
        'relativeDates': relativeDates,
        'taskdServer': taskdServer,
        'taskdCredentials': taskdCredentials,
        'themeMode': themeMode,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        binaryPath: json['binaryPath'] as String,
        dataDir: json['dataDir'] as String,
        taskrcPath: json['taskrcPath'] as String,
        homeDir: json['homeDir'] as String,
        customTabs: (json['customTabs'] as List<dynamic>? ?? [])
            .map((t) => TabDefinition.fromJson(t as Map<String, dynamic>))
            .toList(),
        columns: List<String>.from(
            json['columns'] as List? ?? _defaultColumns),
        relativeDates: json['relativeDates'] as bool? ?? true,
        taskdServer: json['taskdServer'] as String? ?? '',
        taskdCredentials: json['taskdCredentials'] as String? ?? '',
        themeMode: json['themeMode'] as String? ?? 'system',
      );

  String toJsonString() => jsonEncode(toJson());

  factory AppSettings.fromJsonString(String s) =>
      AppSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

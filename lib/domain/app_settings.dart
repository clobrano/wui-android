import 'dart:convert';
import 'tab_definition.dart';

const _defaultColumns = ['id', 'description', 'project', 'priority', 'due'];

class AppSettings {
  final String binaryPath;
  final String dataDir;
  final String taskrcPath;
  final String homeDir;
  // All tabs in display order: built-ins (Next, Waiting, Projects, Tags) +
  // any custom tabs the user has added.
  final List<TabDefinition> tabs;
  final List<String> columns;
  final bool relativeDates;
  final String taskdServer;
  final String taskdCredentials;
  /// Base URL of a running wui server, e.g. http://192.168.1.10:7007/api/v1.
  /// When non-empty, RemoteTaskRepository is used instead of the local binary.
  final String remoteServerUrl;
  /// One of 'system', 'light', 'dark'
  final String themeMode;

  // Google Calendar integration
  final bool calendarEnabled;
  final String credentialsPath;
  final String calendarName;
  final String calendarTaskFilter;

  const AppSettings({
    required this.binaryPath,
    required this.dataDir,
    required this.taskrcPath,
    required this.homeDir,
    required this.tabs,
    required this.columns,
    required this.relativeDates,
    this.taskdServer = '',
    this.taskdCredentials = '',
    this.remoteServerUrl = '',
    this.themeMode = 'system',
    this.calendarEnabled = false,
    this.credentialsPath = '',
    this.calendarName = 'To-do',
    this.calendarTaskFilter = 'modified.after:-8h',
  });

  AppSettings copyWith({
    String? binaryPath,
    String? dataDir,
    String? taskrcPath,
    String? homeDir,
    List<TabDefinition>? tabs,
    List<String>? columns,
    bool? relativeDates,
    String? taskdServer,
    String? taskdCredentials,
    String? remoteServerUrl,
    String? themeMode,
    bool? calendarEnabled,
    String? credentialsPath,
    String? calendarName,
    String? calendarTaskFilter,
  }) =>
      AppSettings(
        binaryPath: binaryPath ?? this.binaryPath,
        dataDir: dataDir ?? this.dataDir,
        taskrcPath: taskrcPath ?? this.taskrcPath,
        homeDir: homeDir ?? this.homeDir,
        tabs: tabs ?? this.tabs,
        columns: columns ?? this.columns,
        relativeDates: relativeDates ?? this.relativeDates,
        taskdServer: taskdServer ?? this.taskdServer,
        taskdCredentials: taskdCredentials ?? this.taskdCredentials,
        remoteServerUrl: remoteServerUrl ?? this.remoteServerUrl,
        themeMode: themeMode ?? this.themeMode,
        calendarEnabled: calendarEnabled ?? this.calendarEnabled,
        credentialsPath: credentialsPath ?? this.credentialsPath,
        calendarName: calendarName ?? this.calendarName,
        calendarTaskFilter: calendarTaskFilter ?? this.calendarTaskFilter,
      );

  Map<String, dynamic> toJson() => {
        'binaryPath': binaryPath,
        'dataDir': dataDir,
        'taskrcPath': taskrcPath,
        'homeDir': homeDir,
        'tabs': tabs.map((t) => t.toJson()).toList(),
        'columns': columns,
        'relativeDates': relativeDates,
        'taskdServer': taskdServer,
        'taskdCredentials': taskdCredentials,
        'remoteServerUrl': remoteServerUrl,
        'themeMode': themeMode,
        'calendarEnabled': calendarEnabled,
        'credentialsPath': credentialsPath,
        'calendarName': calendarName,
        'calendarTaskFilter': calendarTaskFilter,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    // Migration: old format stored only custom tabs under 'customTabs'.
    // New format stores all tabs (including built-ins) under 'tabs'.
    final List<TabDefinition> tabs;
    if (json.containsKey('tabs')) {
      tabs = (json['tabs'] as List<dynamic>)
          .map((t) => TabDefinition.fromJson(t as Map<String, dynamic>))
          .toList();
    } else if (json.containsKey('customTabs')) {
      final custom = (json['customTabs'] as List<dynamic>)
          .map((t) => TabDefinition.fromJson(t as Map<String, dynamic>))
          .toList();
      tabs = [...TabDefinition.defaults, ...custom];
    } else {
      tabs = List.from(TabDefinition.defaults);
    }

    return AppSettings(
      binaryPath: json['binaryPath'] as String,
      dataDir: json['dataDir'] as String,
      taskrcPath: json['taskrcPath'] as String,
      homeDir: json['homeDir'] as String,
      tabs: tabs,
      columns: List<String>.from(json['columns'] as List? ?? _defaultColumns),
      relativeDates: json['relativeDates'] as bool? ?? true,
      taskdServer: json['taskdServer'] as String? ?? '',
      taskdCredentials: json['taskdCredentials'] as String? ?? '',
      remoteServerUrl: json['remoteServerUrl'] as String? ?? '',
      themeMode: json['themeMode'] as String? ?? 'system',
      calendarEnabled: json['calendarEnabled'] as bool? ?? false,
      credentialsPath: json['credentialsPath'] as String? ?? '',
      calendarName: json['calendarName'] as String? ?? 'To-do',
      calendarTaskFilter:
          json['calendarTaskFilter'] as String? ?? 'modified.after:-8h',
    );
  }

  String toJsonString() => jsonEncode(toJson());

  factory AppSettings.fromJsonString(String s) =>
      AppSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

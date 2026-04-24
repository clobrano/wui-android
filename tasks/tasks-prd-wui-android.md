## Relevant Files

### Core App
- `lib/main.dart` - App entry point; wraps app in `ProviderScope`, kicks off binary extraction
- `lib/app.dart` - `go_router` route definitions for all screens
- `lib/theme.dart` - Material Design 3 `ThemeData` (light + dark, color scheme, monospace text theme)

### Domain Models
- `lib/domain/task.dart` - `Task` data class with all Taskwarrior fields + `fromJson` factory
- `lib/domain/annotation.dart` - `Annotation` data class (entry timestamp + description)
- `lib/domain/tab_definition.dart` - `TabDefinition` model (name, filter string, sort field/direction)
- `lib/domain/app_settings.dart` - `AppSettings` model (binary path, data dir, taskrc path, tabs, columns, relative dates flag)

### Data Layer
- `lib/data/binary_manager.dart` - ABI detection, asset extraction to private dir, chmod on first launch
- `lib/data/taskwarrior_binary_runner.dart` - Thin wrapper around `dart:io Process.run` with env vars
- `lib/data/task_repository.dart` - Abstract `TaskRepository` interface (all async methods)
- `lib/data/taskwarrior_repository.dart` - Concrete implementation; calls runner, parses JSON/text output
- `lib/data/settings_repository.dart` - `SharedPreferences`-backed persistence for `AppSettings`
- `test/data/task_json_test.dart` - Unit tests for `Task.fromJson` with sample `task export` JSON
- `test/data/taskwarrior_repository_test.dart` - Integration tests against the real binary (run on device/emulator)

### State Management (Riverpod Providers)
- `lib/providers/task_providers.dart` - `AsyncNotifier` providers for task list, detail, mutation ops
- `lib/providers/settings_provider.dart` - Provider for `AppSettings` (read + notifier for writes)
- `lib/providers/autocomplete_provider.dart` - Projects, tags, and UDAs loaded once per session

### Screens
- `lib/presentation/screens/task_list_screen.dart` - Main screen (AppBar, TabBar, FAB, task list)
- `lib/presentation/screens/task_detail_screen.dart` - Full-screen task detail view
- `lib/presentation/screens/task_form_screen.dart` - Shared create/modify screen (raw + form modes)
- `lib/presentation/screens/filter_screen.dart` - Filter overlay/bottom sheet (raw + guided modes)
- `lib/presentation/screens/settings_screen.dart` - Settings UI (all FR-50 through FR-54)
- `lib/presentation/screens/onboarding_screen.dart` - First-launch walkthrough (shown once)

### Widgets
- `lib/presentation/widgets/task_row_widget.dart` - Single list row with color-coding and Slidable wrapping
- `lib/presentation/widgets/task_color_coding.dart` - Pure functions: priority color, due-date urgency color
- `lib/presentation/widgets/grouped_task_list_view.dart` - Projects/Tags view with collapsible section headers
- `lib/presentation/widgets/tab_bar_widget.dart` - Scrollable tab bar merging built-in + user-defined tabs
- `lib/presentation/widgets/date_field_widget.dart` - Shared date field + `showDatePicker` launcher
- `lib/presentation/widgets/undo_snackbar.dart` - Helper that shows a 4-second undo `SnackBar`
- `lib/presentation/widgets/raw_input_field.dart` - Monospace `TextField` with token autocomplete overlay
- `test/presentation/widgets/task_row_widget_test.dart` - Widget tests for color-coding logic

### Assets & Android Config
- `assets/binaries/arm64-v8a/task` - Taskwarrior 3.x ARM64 binary (sourced from Termux packages)
- `assets/binaries/armeabi-v7a/task` - Taskwarrior 3.x ARMv7 binary (sourced from Termux packages)
- `pubspec.yaml` - Dependencies and asset bundle declarations
- `android/app/build.gradle` - `minSdkVersion 26`, compile/target SDK
- `android/app/src/main/AndroidManifest.xml` - App label, package name; storage permissions if needed

### Notes
- Run widget/unit tests with `flutter test` from the project root.
- Integration tests that actually invoke the `task` binary require a device or emulator: `flutter test integration_test/`.
- The `go.mod` file at the repo root is a leftover and should be removed — this is a Flutter project.
- All `task` subprocess calls are `async`; never call them from a `build()` method directly — always go through a Riverpod provider.
- Binary assets are large (~3 MB each); declare them under `assets:` in `pubspec.yaml` with exact paths so Flutter bundles only what is declared.

---

## Tasks

- [ ] 1.0 Flutter Project Setup & Architecture Scaffolding
  - [ ] 1.1 Remove the stray `go.mod` from the repo root and run `flutter create --org com.clobrano --project-name wui_android .` to scaffold the Flutter project in the working directory
  - [ ] 1.2 Add all required dependencies to `pubspec.yaml`: `flutter_riverpod`, `go_router`, `flutter_slidable`, `path_provider`, `shared_preferences`, `intl`
  - [ ] 1.3 Create the folder structure under `lib/`: `domain/`, `data/`, `providers/`, `presentation/screens/`, `presentation/widgets/`
  - [ ] 1.4 Create `lib/theme.dart` with a Material Design 3 `ThemeData` for both light and dark modes; define a secondary `monospaceTextTheme` using `RobotoMono` for raw input fields
  - [ ] 1.5 Set up `go_router` in `lib/app.dart` with named routes for: task list (root), task detail, task form (create), task form (modify), filter, settings, onboarding
  - [ ] 1.6 Set up `ProviderScope` in `lib/main.dart` around the root `MaterialApp.router`
  - [ ] 1.7 Set `minSdkVersion 26` in `android/app/build.gradle` and update the app label in `AndroidManifest.xml`
  - [ ] 1.8 Declare `assets/binaries/arm64-v8a/task` and `assets/binaries/armeabi-v7a/task` under `flutter: assets:` in `pubspec.yaml` (even before the files exist, so the build config is ready)
  - [ ] 1.9 Verify the project builds and runs on an emulator with `flutter run` showing the default placeholder screen

- [ ] 2.0 Taskwarrior Binary Bundling & Process Runner
  - [ ] 2.1 Download Taskwarrior 3.x pre-built binaries for `arm64-v8a` and `armeabi-v7a` from the Termux bootstrap package repository (check `https://github.com/termux/termux-packages` for the `taskwarrior` package build recipe and release artifacts)
  - [ ] 2.2 Place the downloaded binaries at `assets/binaries/arm64-v8a/task` and `assets/binaries/armeabi-v7a/task` and confirm `flutter build apk` bundles them without errors
  - [ ] 2.3 Implement `lib/data/taskwarrior_binary_runner.dart`: a class with a single `Future<ProcessResult> run(List<String> args, {Map<String, String> env})` method using `dart:io Process.run`; it should capture both stdout and stderr and throw a typed `TaskwarriorException` on non-zero exit codes
  - [ ] 2.4 Implement `lib/data/binary_manager.dart`: on `initialize()`, detect the device ABI from `dart:io Platform.version` or via a method channel, load the correct asset, write it to `getApplicationSupportDirectory()/bin/task`, and set it executable with `Process.run('chmod', ['755', path])`
  - [ ] 2.5 Add a version-check mechanism in `BinaryManager`: store the bundled binary version in `SharedPreferences` and re-extract if it differs (handles app upgrades)
  - [ ] 2.6 Call `BinaryManager.initialize()` in `main()` before `runApp()` and surface any failure on the onboarding/splash screen
  - [ ] 2.7 Write a manual integration test: after extraction, run `task --version` via `TaskwarriorBinaryRunner` and print the result to verify the binary executes correctly on device

- [ ] 3.0 Data Layer: Task Model, Repository & Settings
  - [ ] 3.1 Define `lib/domain/task.dart`: `Task` class with all fields (`uuid`, `id`, `description`, `project`, `tags`, `priority`, `status`, `urgency`, `due`, `scheduled`, `wait`, `start`, `entry`, `modified`, `end`, `depends`, `annotations`, `udas`); implement `Task.fromJson(Map<String, dynamic>)` mapping from `task export` JSON field names (e.g., `"due"` is ISO 8601 compact: `"20260425T120000Z"`)
  - [ ] 3.2 Define `lib/domain/annotation.dart`: `Annotation` class with `entry` (`DateTime`) and `description` (`String`), with a `fromJson` factory
  - [ ] 3.3 Define `lib/data/task_repository.dart`: abstract class with methods `getTasks`, `addTask`, `modifyTask`, `doneTask`, `deleteTask`, `annotateTask`, `startTask`, `stopTask`, `undoLast`, `getProjects`, `getTags`, `getUdas` — all returning `Future<T>`
  - [ ] 3.4 Implement `getTasks(String filter)` in `TaskwarriorRepository`: run `task [filter] export`, parse stdout as a JSON array into `List<Task>`, handle empty list (no tasks returns `[]` not an error)
  - [ ] 3.5 Implement `addTask(String args)`: run `task add <args split by whitespace>`, return void, throw on non-zero exit
  - [ ] 3.6 Implement `modifyTask(String uuid, String args)`: run `task <uuid> modify <args>`
  - [ ] 3.7 Implement `doneTask(String uuid)`: run `task <uuid> done`
  - [ ] 3.8 Implement `deleteTask(String uuid)`: run `task <uuid> delete rc.confirmation=off`
  - [ ] 3.9 Implement `annotateTask(String uuid, String text)`: run `task <uuid> annotate <text>`
  - [ ] 3.10 Implement `startTask(String uuid)` and `stopTask(String uuid)`
  - [ ] 3.11 Implement `undoLast()`: run `task undo rc.confirmation=off`
  - [ ] 3.12 Implement `getProjects()`: run `task _projects`, split stdout by newline, return `List<String>`
  - [ ] 3.13 Implement `getTags()`: run `task _tags`, same pattern
  - [ ] 3.14 Implement `getUdas()`: run `task _udas`, parse into a `Map<String, String>` (name → type)
  - [ ] 3.15 Define `lib/domain/app_settings.dart` and `lib/data/settings_repository.dart`: persist/load `binaryPath`, `dataDir`, `taskrcPath`, `tabs` (list of `TabDefinition`), `columns` (ordered list of column names), `relativeDates` flag using `SharedPreferences`; provide sensible defaults
  - [ ] 3.16 Register `TaskRepository`, `SettingsRepository`, and `BinaryManager` as Riverpod `Provider`s in `lib/providers/`
  - [ ] 3.17 Write unit tests in `test/data/task_json_test.dart` using sample JSON strings from `task export` to verify `Task.fromJson` parses all field types correctly (dates, tags list, annotations, udas map)

- [ ] 4.0 Main Task List Screen & Tab Bar
  - [ ] 4.1 Create `lib/presentation/screens/task_list_screen.dart`: `Scaffold` with `AppBar` (title, filter icon, overflow menu with Settings), a `TabBar` at the top of the body, a `ListView` in the body, and a `FloatingActionButton`
  - [ ] 4.2 Define built-in `TabDefinition` constants: Next (`status:pending -WAITING`, sort by urgency desc), Waiting (`status:waiting`), Projects (special grouping mode), Tags (special grouping mode)
  - [ ] 4.3 Build `lib/presentation/widgets/tab_bar_widget.dart`: a `TabBar` / `DefaultTabController` that merges built-in tabs with user-defined tabs from `settingsProvider`; tab names truncate with ellipsis at ~12 chars
  - [ ] 4.4 Create `tasksProvider` in `lib/providers/task_providers.dart` as a `AsyncNotifierProvider` that takes the active tab's filter string and calls `taskRepository.getTasks(filter)`; expose a `refresh()` method
  - [ ] 4.5 Wire `TabBarView` so switching tabs triggers the correct `tasksProvider` filter; use `TabController.addListener` or `go_router` query params to track active tab
  - [ ] 4.6 Build `lib/presentation/widgets/task_row_widget.dart`: a `ListTile`-based widget showing description (bold), project (subtitle), and a trailing row of priority chip + due date + urgency score
  - [ ] 4.7 Implement `lib/presentation/widgets/task_color_coding.dart`: pure functions `priorityColor(BuildContext, String priority)` and `dueDateColor(BuildContext, DateTime? due, String status)` that return `Color` using `ColorScheme` tokens (overdue = `error`, today = `tertiary`, soon = `secondary`, etc.)
  - [ ] 4.8 Apply color-coding in `TaskRowWidget`: left border `Container` for active tasks (play icon color), opacity reduction for waiting tasks, background tint from priority color
  - [ ] 4.9 Wrap `TaskRowWidget` in `flutter_slidable`'s `Slidable` widget: right action (green, check icon, "Done"), left action (red, trash icon, "Delete")
  - [ ] 4.10 Implement swipe-right handler: call `taskRepository.doneTask(uuid)`, then `tasksProvider.refresh()`, then show undo `SnackBar`
  - [ ] 4.11 Implement swipe-left handler: show `AlertDialog` ("Delete this task?"), on confirm call `taskRepository.deleteTask(uuid)`, refresh, show undo `SnackBar`
  - [ ] 4.12 Implement `lib/presentation/widgets/undo_snackbar.dart`: shows a `SnackBar` with label and "Undo" `SnackBarAction`; on tap calls `taskRepository.undoLast()` then refreshes; auto-dismisses after 4 seconds
  - [ ] 4.13 Add `RefreshIndicator` wrapping the `ListView` to support pull-to-refresh (calls `tasksProvider.refresh()`)
  - [ ] 4.14 Show an empty-state `Center` widget (icon + message) when the task list is empty

- [ ] 5.0 Project & Tag Grouping Views
  - [ ] 5.1 Implement `groupTasksByProject(List<Task> tasks)` function: returns a `Map<String, List<Task>>` keyed by project name (preserving dot-notation), computed completion % = done tasks / total tasks with that project value
  - [ ] 5.2 Implement `groupTasksByTag(List<Task> tasks)` function: returns a `Map<String, List<Task>>` where each task appears under every one of its tags
  - [ ] 5.3 Build `lib/presentation/widgets/grouped_task_list_view.dart`: uses `CustomScrollView` with `SliverList` alternating between section header slivers and task row slivers per group
  - [ ] 5.4 Build `ProjectGroupHeader` widget: displays project name (monospace), task count badge, and a linear completion progress indicator (e.g., `LinearProgressIndicator` with % text)
  - [ ] 5.5 Build `TagGroupHeader` widget: displays tag name with `#` prefix and task count
  - [ ] 5.6 Track collapsed/expanded state per group name in a local `StateProvider<Set<String>>`; tapping a header toggles its name in the set; when collapsed, its task slivers render as zero-height
  - [ ] 5.7 Wire the **Projects** tab: call `tasksProvider` with no filter (fetch all tasks), apply `groupTasksByProject`, pass result to `GroupedTaskListView`
  - [ ] 5.8 Wire the **Tags** tab: same pattern with `groupTasksByTag`

- [ ] 6.0 Task Detail View
  - [ ] 6.1 Create `lib/presentation/screens/task_detail_screen.dart` accepting a `uuid` route parameter; fetch the task via a `FutureProvider.family` that calls `getTasks(uuid)` and takes the first result
  - [ ] 6.2 Build a metadata section: a `Card` with rows for each field (UUID, ID, Status chip, Description, Project, Priority, Tags, Urgency) — display "—" for null/empty fields
  - [ ] 6.3 Implement dual date display helper: given a `DateTime`, return a formatted string `"Apr 25, 2026 · 3 days from now"` using `intl` `DateFormat` + a custom relative time function (covers seconds/minutes/hours/days/weeks/months/years)
  - [ ] 6.4 Build a dates section: show all date fields (due, scheduled, wait, start, entry, modified, end) using the dual date display; hide fields that are null
  - [ ] 6.5 Build an annotations section: `ListView` of annotation tiles each showing relative timestamp on the left and annotation text on the right
  - [ ] 6.6 Add an "Add annotation" button (outlined button or secondary FAB) that opens a `showDialog` with a `TextField`; on submit calls `annotateTask(uuid, text)` then refreshes the detail screen
  - [ ] 6.7 Build a dependencies section: for each UUID in `task.depends`, show a `ListTile` with ✓ or ○ based on whether the dependent task's status is `completed`; fetch dependency descriptions via a separate `getTasks` call filtered by UUIDs
  - [ ] 6.8 Build a UDAs section: only shown if `udaProvider` returns non-empty; display each UDA key-value pair as a row
  - [ ] 6.9 Add a **Start / Stop** `IconButton` in the `AppBar`: shows play icon if task is not active, stop icon if active; calls `startTask` or `stopTask` then refreshes; shows undo SnackBar
  - [ ] 6.10 Add an **Edit** `IconButton` in the `AppBar` that navigates to `TaskFormScreen` in modify mode, passing the full `Task` object

- [ ] 7.0 Task Creation & Modification Screens
  - [ ] 7.1 Create `lib/presentation/screens/task_form_screen.dart` that accepts a `mode` enum (`create` / `modify`) and an optional `Task` for pre-population; the `AppBar` title changes accordingly
  - [ ] 7.2 Build the mode toggle: a `SegmentedButton` in the `AppBar` with "Raw" and "Form" segments; tracks selected mode in local state
  - [ ] 7.3 Build raw mode UI: a full-width `TextField` using the monospace text theme, placeholder text `"e.g. Buy milk due:tomorrow +shopping priority:H"`, auto-focused on open
  - [ ] 7.4 Build form mode UI: `OutlinedTextField` for Description (required), `Autocomplete<String>` for Project, tag chip input for Tags, `DropdownButton` for Priority (None/Low/Medium/High), and `DateFieldWidget` for Due and Scheduled dates
  - [ ] 7.5 Create `lib/presentation/widgets/date_field_widget.dart`: a tappable field that calls `showDatePicker` and formats the selected `DateTime` as `YYYY-MM-DD` for Taskwarrior args
  - [ ] 7.6 Create `lib/providers/autocomplete_provider.dart`: `projectsProvider` and `tagsProvider` as `FutureProvider`s that call `getProjects()` and `getTags()` once per session (cached by Riverpod)
  - [ ] 7.7 Implement token autocomplete for raw mode in `lib/presentation/widgets/raw_input_field.dart`: detect cursor position within `project:`, `+`, `priority:`, `due:`, or `scheduled:` tokens; show a `ListOverlay` of matching suggestions from `projectsProvider` / `tagsProvider`; selecting a suggestion completes the token in-place
  - [ ] 7.8 Implement `_formToArgs(formState) → String`: serializes form fields to a Taskwarrior argument string (e.g., `"description project:X +tag1 +tag2 priority:H due:2026-04-25"`)
  - [ ] 7.9 Wire create submit button: call `taskRepository.addTask(args)`, on success `context.pop()` and call `tasksProvider.refresh()`, on `TaskwarriorException` show the error text in a `SnackBar` without closing the screen
  - [ ] 7.10 Wire modify submit button: call `taskRepository.modifyTask(task.uuid, args)`, on success `context.pop()` twice (back to detail) and refresh, on error show `SnackBar`
  - [ ] 7.11 Pre-populate form mode fields in modify mode: map each `Task` field to its form widget's initial value when `mode == modify`

- [ ] 8.0 Filter / Search
  - [ ] 8.1 Create `lib/presentation/screens/filter_screen.dart` as a modal bottom sheet (`showModalBottomSheet`) with drag handle, title row, and mode toggle
  - [ ] 8.2 Build raw filter mode: monospace `TextField` auto-focused on open, with a `ListView` of recent filter strings below it (tapping a history item fills the field)
  - [ ] 8.3 Build guided filter mode: `DropdownButton` for Project (from `projectsProvider`), `Wrap` of `FilterChip`s for Tags (multi-select), `Wrap` of `FilterChip`s for Priority, `RadioListTile`s for Status, and two `DateFieldWidget`s for due-date range
  - [ ] 8.4 Implement `_guidedToFilter(guidedState) → String`: serialize guided selections to a Taskwarrior filter string (e.g., `"project:Work +urgent priority:H status:pending due.after:2026-04-22 due.before:2026-04-30"`)
  - [ ] 8.5 Create `activeFilterProvider` as a `StateProvider<String?>` in `lib/providers/task_providers.dart`; the filter screen sets this on "Apply"
  - [ ] 8.6 Modify `tasksProvider` to append `activeFilterProvider.state` to the tab's base filter when non-null
  - [ ] 8.7 Show a filter badge in the `AppBar`: when `activeFilterProvider` is non-null, tint the filter icon or add a `Badge` widget with a count
  - [ ] 8.8 Implement filter history: on apply, prepend the filter string to a `SharedPreferences` list capped at 20 entries; load history in `filterHistoryProvider`
  - [ ] 8.9 Add a "Clear filter" icon button in the `AppBar` (visible only when a filter is active) that sets `activeFilterProvider` to null and refreshes the list

- [ ] 9.0 Settings Screen
  - [ ] 9.1 Create `lib/presentation/screens/settings_screen.dart` as a pushed route with back navigation; use `ListView` of `ListTile` groups with section headers
  - [ ] 9.2 Build **Binary path** setting: `ListTile` with current value subtitle, tapping opens a text-entry `AlertDialog`; defaults to "(bundled)" which maps to the extracted binary path
  - [ ] 9.3 Build **Data directory** setting: same text-entry pattern; shows the current `TASKDATA` path; changing this value updates `settingsRepository` and takes effect on next task load
  - [ ] 9.4 Build **Taskrc path** setting: same pattern for `TASKRC`
  - [ ] 9.5 Build **"Test binary"** action `ListTile`: tapping runs `task --version` via `TaskwarriorBinaryRunner` and shows the stdout result in an `AlertDialog`; shows an error if the binary fails
  - [ ] 9.6 Build **Tab definitions** editor: a `ReorderableListView` of custom tab entries; each entry shows name + filter string; a trailing delete icon removes the tab; a `FloatingActionButton` in this sub-screen adds a new tab via a dialog asking for name, filter string, sort field (dropdown), and sort direction (toggle)
  - [ ] 9.7 Build **Column layout** selector: a `ReorderableListView` of available column names (id, description, project, priority, due, scheduled, urgency, tags) with `CheckboxListTile`s for visibility toggle
  - [ ] 9.8 Build **Relative dates** `SwitchListTile`: toggles `appSettings.relativeDates`; change is persisted immediately
  - [ ] 9.9 All setting changes must call `settingsRepository.save(updatedSettings)` and invalidate any dependent providers (e.g., `tasksProvider`, `settingsProvider`) so the UI reflects changes without a restart

- [ ] 10.0 Polish: Error Handling, Empty States & First-Launch Experience
  - [ ] 10.1 Build `lib/presentation/screens/onboarding_screen.dart`: shown only on first launch (tracked via `SharedPreferences`); explains the app briefly and confirms the binary was extracted successfully; has a "Get started" button that marks onboarding complete and navigates to the task list
  - [ ] 10.2 Generate a default `.taskrc` on first launch if none exists at the configured path: write a minimal file with `data.location=<dataDir>` using `dart:io File.writeAsString`; log the action
  - [ ] 10.3 Add `AsyncValue.when(loading:, error:, data:)` handling in `TaskListScreen`: show `CircularProgressIndicator` while loading, an error widget (icon + message + "Retry" button) on error, and the list on success
  - [ ] 10.4 Add per-tab empty-state messages: Next tab → "No pending tasks. Tap + to add one.", Waiting tab → "No waiting tasks.", Projects/Tags → "No projects/tags found."
  - [ ] 10.5 Implement a global `ProviderObserver` in `main.dart` that logs `TaskwarriorException`s and shows a persistent error banner for unrecoverable failures (e.g., binary not found after extraction)
  - [ ] 10.6 Ensure the delete confirmation `AlertDialog` (swipe-left) clearly states the task description so users know what they are deleting
  - [ ] 10.7 Measure `task export` round-trip time manually on a mid-range device with 200+ tasks; if > 1.5 s, investigate running `task` with `rc.json.array=on` and pre-filtering to reduce output size
  - [ ] 10.8 Write widget tests in `test/presentation/widgets/task_row_widget_test.dart` that verify: overdue task gets error color, high-priority task gets red tint, active task shows start indicator, waiting task is dimmed
  - [ ] 10.9 Set the Android app name to "WUI" (or placeholder), set `package="com.clobrano.wui_android"` in `AndroidManifest.xml`, and add a placeholder app icon (can be updated later)
  - [ ] 10.10 Do a full end-to-end smoke test on a physical device or emulator: create a task, verify it appears in the list, complete it with swipe-right, undo, modify it via both raw and form modes, view the detail screen, add an annotation, and delete the task

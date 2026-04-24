# PRD: WUI for Android

**Status:** Draft  
**Date:** 2026-04-22  
**Author:** Generated from user requirements + WUI codebase analysis

---

## 1. Introduction / Overview

**WUI for Android** is a mobile task management application for Android that replicates the core functionality of [WUI](https://github.com/clobrano/wui), the keyboard-driven terminal UI for Taskwarrior. The app bundles a pre-compiled ARM `task` binary directly inside the APK, so users need no external tools (no Termux, no root). Built with Flutter and Material Design 3, it provides a touch-first interface that serves both existing Taskwarrior power users wanting mobile parity and new users discovering Taskwarrior for the first time.

The app is a thin UI layer over the bundled `task` CLI binary — all data operations go through `task export` (JSON), `task add`, `task modify`, etc., exactly as WUI does on the desktop.

---

## 2. Goals

1. Deliver a fully functional Taskwarrior front-end on Android with zero dependency on Termux or any other external app.
2. Replicate WUI's core task management features in a touch-first, Material Design 3 interface.
3. Support both power users (raw Taskwarrior syntax) and newcomers (guided form) for task creation, modification, and filtering — with a mode toggle.
4. Provide a full settings screen comparable to WUI's `config.yaml` (tab definitions, column layout, binary/data paths).
5. Keep the architecture simple and auditable: the app never reads or writes Taskwarrior data files directly; it only invokes the `task` binary.

---

## 3. User Stories

| ID | Story |
|----|-------|
| US-1 | As a **Taskwarrior power user**, I want to view tasks in named tabs with custom filter strings so I see the same views I have in WUI on my desktop. |
| US-2 | As a **power user**, I want to create and modify tasks with raw Taskwarrior syntax (e.g., `Buy milk due:tomorrow +shopping`) so I don't learn a new paradigm. |
| US-3 | As a **new user**, I want a guided form with separate fields (description, project, tags, priority, due date) so I can manage tasks without knowing Taskwarrior syntax. |
| US-4 | As a **mobile user**, I want to complete tasks by swiping right and delete them by swiping left so common actions are fast and gestural. |
| US-5 | As a **project-oriented user**, I want tasks grouped by project or tag with completion percentages so I can track initiative progress. |
| US-6 | As **any user**, I want a full detail view showing metadata, annotations, and dependencies so I understand the full context of a task. |
| US-7 | As a **power user**, I want a filter bar accepting raw Taskwarrior syntax with history so I can narrow to any task set quickly. |
| US-8 | As a **new user**, I want a guided filter builder (dropdowns for project, tag, priority, date range) so I can filter without knowing syntax. |
| US-9 | As **any user**, I want an undo action after every mutating operation so I can recover from mistakes. |
| US-10 | As an **advanced user**, I want to configure tab definitions, column layout, and data paths in a settings screen so the app matches my Taskwarrior setup. |

---

## 4. Functional Requirements

### 4.1 Taskwarrior Binary

**FR-1.** The APK must bundle pre-compiled `task` binaries for `arm64-v8a` (primary) and `armeabi-v7a` (fallback) in the Flutter `assets/` directory.

**FR-2.** On first launch, the app must extract the correct ABI binary to the app's private files directory and set it as executable (`chmod 755`).

**FR-3.** All task data reads and writes must be performed exclusively by invoking the bundled `task` binary via `Process.run`. The app must never read or write Taskwarrior data files directly.

**FR-4.** Every `task` subprocess invocation must pass `TASKDATA` and `TASKRC` as environment variables, along with `HOME` pointing to the app's private directory.

**FR-5.** The default Taskwarrior data directory must be `<app private storage>/taskdata`. This path must be user-configurable in settings.

**FR-6.** On first launch, if no Taskwarrior data exists at the configured path, the app must silently initialize it (equivalent to running `task` for the first time) so the user lands on an empty task list — not an error screen.

**FR-7.** The app must detect and surface binary execution errors (non-zero exit codes, missing binary) as user-visible error dialogs, not silent failures.

### 4.2 Task List View

**FR-8.** The main screen must display tasks as rows in a scrollable list, with the active tab's filter and sort applied.

**FR-9.** Each task row must show at minimum: description, project, priority, due date, and urgency score. Displayed columns must be configurable in settings.

**FR-10.** Task rows must be color-coded by:
- **Priority**: High → red tint, Medium → orange tint, Low → green tint
- **Due date**: Overdue → red, Due today → orange, Due within 7 days → yellow, Normal → no tint
- **Active status**: A started task must show a distinct visual indicator (e.g., colored left border or play icon)
- **Waiting status**: A waiting task must appear visually dimmed

**FR-11.** The task list must refresh automatically after any mutating operation (add, modify, complete, delete, annotate, start/stop).

**FR-12.** The task list must support pull-to-refresh for a manual reload.

### 4.3 Tabs / Sections

**FR-13.** The app must display a horizontal scrollable tab bar.

**FR-14.** The following built-in tabs must be present and non-deletable:
- **Next**: filter `status:pending -WAITING`, sorted by urgency descending
- **Waiting**: filter `status:waiting`
- **Projects**: grouping view — tasks grouped by `project` field
- **Tags**: grouping view — tasks grouped by tag

**FR-15.** Users must be able to define custom tabs in settings, each specifying: name, Taskwarrior filter string, sort field, and sort direction.

**FR-16.** Each tab applies its own filter and sort independently; switching tabs reloads the list with the new filter.

**FR-17.** Tab names that overflow the tab bar must be truncated with an ellipsis.

### 4.4 Project & Tag Grouping Views

**FR-18.** The **Projects** tab must group tasks into section headers by `project` value, each showing: project name, task count, and completion percentage (completed / total tasks for that project).

**FR-19.** Nested project hierarchies using dot notation (e.g., `Work.Backend.API`) must be preserved and displayed at full depth.

**FR-20.** The **Tags** tab must group tasks by tag. A task with multiple tags must appear in each relevant tag group.

**FR-21.** Each group section header must be tappable to collapse or expand the task list beneath it.

### 4.5 Task Detail View

**FR-22.** Tapping a task row must navigate to a full-screen Task Detail View (pushed route).

**FR-23.** The Task Detail View must display all standard Taskwarrior fields:
- UUID, ID, status (color-coded chip)
- Description, project, priority
- Tags (user tags + virtual tags: ACTIVE, WAITING)
- All date fields: due, scheduled, wait, start, entry, modified, end
- Urgency score
- Depends (blocking/blocked task list with ✓/○ indicators)
- UDA values (if defined in `.taskrc`, auto-detected via `task _udas`)

**FR-24.** Date fields must display both the absolute date and a human-readable relative time (e.g., "Apr 25, 2026 · 3 days from now").

**FR-25.** Annotations must be listed with their creation timestamp and relative time (e.g., "Today, 14:32 · 2 hours ago — annotation text").

**FR-26.** From the Task Detail View, the user must be able to add a new annotation via a dedicated "Add annotation" button that opens a text input dialog.

**FR-27.** From the Task Detail View, the user must be able to start/stop the task (toggle), triggering `task <uuid> start` or `task <uuid> stop`.

**FR-28.** From the Task Detail View, the user must be able to open the task modification screen (see §4.7).

### 4.6 Task Creation

**FR-29.** A Floating Action Button (FAB) must be visible on the main task list screen at all times (except when the keyboard is open).

**FR-30.** Tapping the FAB must open a Task Creation screen with two input modes, switchable via a toggle in the screen's app bar:
- **Raw mode**: a single text field accepting full Taskwarrior `add` syntax (e.g., `Buy milk due:tomorrow +shopping priority:H project:Personal`)
- **Form mode**: separate labeled fields — Description (required), Project (text with autocomplete), Tags (chip input with autocomplete), Priority (dropdown: None / Low / Medium / High), Due date (date picker), Scheduled date (date picker)

**FR-31.** In raw mode, the text field must offer inline autocomplete suggestions for `project:`, `+tag`, `priority:`, `due:`, and `scheduled:` tokens. Suggestions for projects and tags must be loaded from `task _projects` and `task _tags`.

**FR-32.** A calendar-based date picker must be available:
- In form mode: opens when the user taps a date field
- In raw mode: offers a date picker popup when the cursor is inside a `due:` or `scheduled:` value

**FR-33.** Submitting the creation form must execute `task add <arguments>` and, on success, dismiss the screen and refresh the task list.

**FR-34.** On error (non-zero exit from `task add`), the app must display the error message from stderr in a visible snackbar or dialog — the creation screen must remain open.

### 4.7 Task Modification

**FR-35.** The Task Modification screen must be reachable from the Task Detail View via an "Edit" button/icon.

**FR-36.** The modification screen must support the same two modes (raw syntax / guided form) as task creation, with a mode toggle.

**FR-37.** In form mode, all fields must be pre-populated with the task's current values.

**FR-38.** Submitting the modification must execute `task <uuid> modify <arguments>`. On success, the task detail view must refresh to show updated values.

### 4.8 Swipe Gestures on Task Rows

**FR-39.** Swiping a task row to the **right** must mark the task as done:
- Executes `task <uuid> done`
- The row must animate out of the list
- A snackbar must appear: "Task completed. **Undo**" (tappable action)

**FR-40.** Swiping a task row to the **left** must trigger a delete confirmation dialog. On confirmation:
- Executes `task <uuid> delete rc.confirmation=off`
- The row must animate out
- A snackbar must appear: "Task deleted. **Undo**" (tappable action)

**FR-41.** During a swipe gesture, the row background must reveal a contextual color and icon:
- Right swipe: green background, checkmark icon
- Left swipe: red background, trash/delete icon

### 4.9 Filter / Search

**FR-42.** A search/filter icon in the app bar must open a filter overlay or bottom sheet.

**FR-43.** The filter overlay must support two modes, togglable:
- **Raw mode**: a single text field accepting Taskwarrior filter syntax (e.g., `status:pending +work due.before:eow`)
- **Guided mode**: UI controls for project (select from list), tags (multi-select chips), priority (multi-select chips), status (pending/waiting/completed), and due date range (start/end date pickers)

**FR-44.** An applied filter must persist while the overlay is closed, indicated by a filter badge (e.g., a highlighted filter icon or a chip in the app bar showing the active filter).

**FR-45.** The raw filter input must maintain a history of previously used filter strings. History must be accessible as a list of suggestions below the input field.

**FR-46.** A "Clear filter" action must remove the applied filter and restore the tab's default filter.

### 4.10 Undo

**FR-47.** After every mutating operation (complete, delete, modify, annotate, start, stop), the app must show a snackbar with an "Undo" action button.

**FR-48.** Tapping "Undo" must execute `task undo rc.confirmation=off` and refresh the task list.

**FR-49.** The undo snackbar must auto-dismiss after 4 seconds if not tapped.

### 4.11 Settings Screen

**FR-50.** A Settings screen must be accessible from the overflow menu (`⋮`) in the app bar.

**FR-51.** The Settings screen must expose the following configurable options:

| Setting | Description | Default |
|---------|-------------|---------|
| Task binary path | Path to the `task` executable | Bundled binary (auto-extracted) |
| Data directory | `TASKDATA` path | `<app private storage>/taskdata` |
| Taskrc path | `TASKRC` path | `<data directory>/.taskrc` |
| Tab definitions | List editor: add/edit/remove tabs (name, filter, sort field, direction) | Built-in tabs only |
| Column layout | Select and order columns shown in the task list | id, description, project, priority, due |
| Relative dates | Toggle absolute vs. relative date display | On |

**FR-52.** The settings screen must provide a "Test binary" action that runs `task --version` and displays the output, confirming the binary works.

**FR-53.** All settings must be persisted locally (Flutter `SharedPreferences` or equivalent).

**FR-54.** Setting changes must take effect on the next task list load (no app restart required).

---

## 5. Non-Goals (Out of Scope for v1.0)

| Feature | Notes |
|---------|-------|
| Multi-select batch operations | Select multiple tasks and bulk-complete/delete/annotate — planned for v1.1 |
| Annotation link opening | Detect URLs in annotations and open in browser |
| Markdown export | Export tasks as markdown checklists to clipboard |
| Google Calendar sync | Sync task due dates to a Google Calendar event |
| Theme / color customization | Custom color palettes; light/dark follows system setting only |
| Taskwarrior Sync Server | No taskd or Taskchampion sync; local-only storage in v1.0 |
| Custom user-defined commands | User-configurable action templates (WUI's `custom_commands`) — planned for v2.0 |
| iOS support | Flutter codebase may enable this later, but only Android is targeted |
| Landscape / tablet split-pane layout | Phone portrait is primary; tablet support is nice-to-have, not required |

---

## 6. Design Considerations

### 6.1 Visual Design
- **Framework**: Flutter stable, Material Design 3 (`useMaterial3: true`, dynamic color where available)
- **Light & dark mode**: Follows system setting; no manual toggle in v1.0
- **Color semantics**: Priority and urgency colors must remain accessible in both light and dark mode. Use semantic color tokens (e.g., `ColorScheme.error` for overdue) rather than hard-coded hex values where possible
- **Typography**: Standard Material 3 type scale for UI chrome. Monospace font (`RobotoMono` or `JetBrainsMono`) for all raw Taskwarrior input fields and filter bars
- **Icons**: Material Icons (outlined style) for all actions

### 6.2 Navigation Structure
```
Bottom Navigation Bar (or Navigation Rail on wide screens):
  ├── Tasks          → Tab bar + Task List
  ├── Projects       → Projects grouping view
  ├── Tags           → Tags grouping view
  └── Search         → Filter/search entry point

Task List → (tap row) → Task Detail (pushed route)
Task Detail → (edit button) → Task Modification (pushed route)
FAB → Task Creation (modal bottom sheet or pushed route)
App bar ⋮ → Settings (pushed route)
```

### 6.3 Input UX
- Raw input fields: monospace font, full-width, with placeholder hint showing example syntax
- Form fields: Material 3 `OutlinedTextField` with floating labels
- Date picker: Material 3 `showDatePicker` or custom calendar grid if more control is needed
- Autocomplete: `RawAutocomplete` / `Autocomplete<T>` widget; project/tag suggestions loaded once per session from `task _projects` and `task _tags`
- Mode toggle (raw ↔ form): segmented button in the screen's app bar

### 6.4 Gesture Model
| Gesture | Action |
|---------|--------|
| Tap task row | Open Task Detail View |
| Swipe right | Mark task done (with undo snackbar) |
| Swipe left | Delete task (with confirmation dialog, then undo snackbar) |
| Long-press task row | Reserved for future multi-select (v1.0: no action) |
| Pull down on list | Refresh task list |
| Tap FAB | Open Task Creation screen |

---

## 7. Technical Considerations

### 7.1 Framework & Target
- **Flutter** stable channel, Dart 3.x
- **Minimum Android SDK**: API 26 (Android 8.0 Oreo)
- **Build output**: Signed APK (and AAB for Play Store if desired)

### 7.2 Taskwarrior Binary Bundling

This is the highest-risk part of the project. The recommended approach:

1. **Cross-compile Taskwarrior 3.x** for Android ARM using the Android NDK (CMake toolchain). Taskwarrior 3.x uses the Taskchampion storage backend (Rust-based); Taskwarrior 2.x is pure C++. Investigate which version is easier to cross-compile — v2.6.x (pure C++) may be significantly simpler to build statically than v3.x (requires Rust + cargo).
2. Produce statically-linked binaries with no runtime library dependencies beyond the Android C library (`libc.so`, `libm.so`, `libdl.so`).
3. Place compiled binaries in Flutter assets:
   - `assets/binaries/arm64-v8a/task`
   - `assets/binaries/armeabi-v7a/task`
4. At app startup, extract the correct ABI binary to `getApplicationSupportDirectory()/bin/task` and call `Process.run('chmod', ['755', binaryPath])`.
5. **Alternative**: Source pre-built binaries from the [Termux packages repository](https://github.com/termux/termux-packages) — Termux already cross-compiles Taskwarrior for Android ARM. Their build scripts are a known-good reference.

### 7.3 Process Execution
- All `task` calls use `dart:io` `Process.run()` (blocking, collects stdout/stderr)
- Never use `Process.start()` for streaming (unnecessary complexity)
- Environment variables per call: `TASKDATA`, `TASKRC`, `HOME` (set to app private dir so `task` can find its lock files)
- Read operations: parse stdout as JSON (`task export`)
- Write operations: capture stderr for error messages; check exit code
- Error surface: non-zero exit → show stderr content in a `SnackBar` with `SnackBarAction` if recoverable

### 7.4 Architecture
```
UI Layer (Flutter Widgets)
  └── ViewModel / State (Riverpod Providers)
        └── TaskRepository (interface)
              └── TaskwarriorRepository (implementation)
                    └── TaskwarriorBinaryRunner (dart:io Process.run)
```
- `TaskRepository` defines async methods: `getTasks(filter)`, `addTask(args)`, `modifyTask(uuid, args)`, `doneTask(uuid)`, `deleteTask(uuid)`, `annotateTask(uuid, text)`, `startTask(uuid)`, `stopTask(uuid)`, `undoLast()`, `getProjects()`, `getTags()`
- `TaskwarriorRepository` implements the interface by invoking the binary and parsing results
- All methods return `Future<T>` and throw typed exceptions on error
- **State management**: Riverpod (recommended over BLoC for Flutter 3.x for its simpler async patterns)

### 7.5 Recommended Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| `flutter_riverpod` | ^2.x | State management |
| `shared_preferences` | ^2.x | Settings persistence |
| `path_provider` | ^2.x | App directory paths |
| `intl` | ^0.19 | Date/time formatting |
| `go_router` | ^13.x | Declarative navigation |
| `flutter_slidable` | ^3.x | Swipe-to-action list tiles |

### 7.6 Android Permissions
- No special permissions required for default operation (app writes only to its private storage)
- If the user overrides the data directory to external storage: handle `READ/WRITE_EXTERNAL_STORAGE` (API < 29) or `MANAGE_EXTERNAL_STORAGE` (API 30+) via a runtime permission request

---

## 8. Success Metrics

| Metric | Target |
|--------|--------|
| Core functionality | All CRUD operations (create, read, modify, complete, delete, annotate) work on a stock Android device without Termux |
| Data integrity | Zero data corruption across 100 consecutive operations; all UUIDs and metadata survive round-trips |
| Performance | Task list with 500+ tasks loads in under 1.5 seconds after binary invocation |
| New user onboarding | A new user can create and complete their first task in under 60 seconds without reading documentation |
| Power user satisfaction | An existing WUI/Taskwarrior user considers the app a viable mobile companion to WUI on desktop |
| Binary startup overhead | `task export` round-trip time is under 500ms on mid-range Android hardware |

---

## 9. Open Questions

| # | Question | Priority |
|---|----------|----------|
| OQ-1 | **Binary build pipeline**: Cross-compiling Taskwarrior 3.x for Android ARM (especially Taskchampion's Rust dependency) is complex. Should the team target Taskwarrior 2.6.x (pure C++) instead for v1.0, even though 3.x is current? | Critical |
| OQ-2 | **Taskwarrior version compatibility**: Taskwarrior 3.x uses the Taskchampion storage format, incompatible with 2.x. Which version should be bundled, and how do we handle users who have existing 2.x data? | Critical |
| OQ-3 | **First-launch taskrc**: If no `.taskrc` exists, should the app generate a minimal default one, or rely on Taskwarrior's built-in defaults? | High |
| OQ-4 | **Desktop-to-Android data transfer**: Without sync server support (v1.0 non-goal), what is the recommended workflow for users who want to transfer existing Taskwarrior data from desktop to Android? (ADB, cloud file sync, manual copy?) | Medium |
| OQ-5 | **UDA detection**: UDAs defined in `.taskrc` should appear in the task detail view. Should the app read `task _udas` once per launch, or on each detail view open? | Medium |
| OQ-6 | **Hardware keyboard shortcuts**: Android devices with Bluetooth keyboards are common. Should v1.0 support keyboard shortcuts mirroring WUI (e.g., `n` = new task, `d` = done, `/` = filter)? | Low |
| OQ-7 | **App name and icon**: "WUI for Android" is a working title. What should the final app name and icon look like? | Low |



OQ-1: I like the idea to use the binaries from Termux if possible
OQ-2: use Taskwarrior 3.x
OQ-3: yes for the default
OQ-4: data will be on disk. Is up to the user sync the data (dropbox, syncthing, ...)
OQ-5: exactly like WUI does
OQ-6: not that common. Not for v1.0
OQ-7: No idea yet


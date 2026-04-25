import 'package:go_router/go_router.dart';
import 'domain/shared_task_data.dart';
import 'domain/task.dart';
import 'presentation/screens/task_detail_screen.dart';
import 'presentation/screens/task_form_screen.dart';
import 'presentation/screens/task_list_screen.dart';
import 'presentation/screens/settings_screen.dart';

final router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      name: 'taskList',
      builder: (context, state) => const TaskListScreen(),
    ),
    GoRoute(
      path: '/tasks/:uuid',
      name: 'taskDetail',
      builder: (context, state) =>
          TaskDetailScreen(uuid: state.pathParameters['uuid']!),
    ),
    GoRoute(
      path: '/form/create',
      name: 'taskCreate',
      builder: (context, state) => TaskFormScreen(
        mode: TaskFormMode.create,
        sharedData: state.extra as SharedTaskData?,
      ),
    ),
    GoRoute(
      path: '/form/edit/:uuid',
      name: 'taskEdit',
      builder: (context, state) => TaskFormScreen(
        mode: TaskFormMode.modify,
        task: state.extra as Task?,
      ),
    ),
    GoRoute(
      path: '/settings',
      name: 'settings',
      builder: (context, state) => const SettingsScreen(),
    ),
  ],
);

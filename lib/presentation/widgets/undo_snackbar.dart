import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/task_providers.dart';

void showUndoSnackBar(
  BuildContext context,
  WidgetRef ref, {
  required String message,
  required String baseFilter,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => ref.read(taskMutationsProvider).undo(baseFilter),
        ),
      ),
    );
}

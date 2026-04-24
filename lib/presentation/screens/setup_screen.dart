import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/binary_manager.dart';

/// Shown when the Taskwarrior binary cannot be initialized at startup.
class SetupScreen extends StatefulWidget {
  final Object error;
  const SetupScreen({super.key, required this.error});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  bool _retrying = false;
  String? _retryError;

  Future<void> _retry() async {
    setState(() {
      _retrying = true;
      _retryError = null;
    });
    try {
      await BinaryManager.initialize();
      // Restart the whole app — easiest way to re-run the full startup path.
      SystemNavigator.pop();
    } catch (e) {
      setState(() => _retryError = e.toString());
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLinux = !Platform.isAndroid;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),
              Icon(Icons.warning_amber_rounded, size: 56, color: cs.error),
              const SizedBox(height: 20),
              Text(
                'Taskwarrior not found',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                widget.error.toString(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontFamily: 'monospace',
                    ),
              ),
              const SizedBox(height: 28),
              if (isLinux) ...[
                Text(
                  'Install Taskwarrior, then relaunch the app:',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                _CodeBlock(
                  context: context,
                  code: 'sudo dnf install task          # Fedora / RHEL\n'
                      'sudo apt install taskwarrior   # Debian / Ubuntu',
                ),
                const SizedBox(height: 8),
                Text(
                  'Or configure a custom binary path in Settings after '
                  'relaunching.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
              ] else ...[
                Text(
                  'The bundled binary could not be extracted. '
                  'Try restarting the app.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (_retryError != null) ...[
                const SizedBox(height: 16),
                Text(
                  _retryError!,
                  style: TextStyle(
                      color: cs.error,
                      fontSize: 13,
                      fontFamily: 'monospace'),
                ),
              ],
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: _retrying ? null : _retry,
                      child: _retrying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Retry'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => SystemNavigator.pop(),
                      child: const Text('Exit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final String code;
  const _CodeBlock({required BuildContext context, required this.code});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        code,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds a URL shared into the app via Android share intent.
/// Set by WuiApp when the MethodChannel delivers a URL;
/// cleared by TaskListScreen after it picks it up.
final sharedUrlProvider =
    NotifierProvider<SharedUrlNotifier, String?>(SharedUrlNotifier.new);

class SharedUrlNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? url) => state = url;
}

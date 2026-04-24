import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kKey = 'filter_history';
const _kMaxHistory = 20;

class FilterHistoryNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kKey) ?? [];
  }

  Future<void> add(String filter) async {
    final current = state.asData?.value ?? [];
    final updated = [filter, ...current.where((f) => f != filter)]
        .take(_kMaxHistory)
        .toList();
    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kKey, updated);
  }

  Future<void> remove(String filter) async {
    final updated = (state.asData?.value ?? []).where((f) => f != filter).toList();
    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kKey, updated);
  }

  Future<void> clear() async {
    state = const AsyncData([]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kKey);
  }
}

final filterHistoryProvider =
    AsyncNotifierProvider<FilterHistoryNotifier, List<String>>(
        FilterHistoryNotifier.new);

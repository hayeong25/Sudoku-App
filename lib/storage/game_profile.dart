import 'dart:convert';

import '../game/puzzle_catalog.dart';
import 'game_store.dart';

final class GameProfile {
  Set<String>? enabledSettings;
  final bestTimes = <SudokuDifficulty, int>{};
  final completedDays = <DateTime, int>{};
  String? activePuzzle;
  String? activeSnapshot;
  DateTime? activeDay;
  int elapsed = 0;
  int mistakes = 0;
  int hints = 2;

  static Future<GameProfile> load(GameProfileStore? store) async {
    final profile = GameProfile();
    try {
      final stored = await store?.readProfile();
      if (stored == null) return profile;
      final data = jsonDecode(stored);
      if (data is! Map<String, dynamic>) return profile;

      final settings = data['settings'];
      if (settings is List)
        profile.enabledSettings = settings.whereType<String>().toSet();
      final times = data['bestTimes'];
      if (times is Map) {
        for (final difficulty in SudokuDifficulty.values) {
          final time = times[difficulty.name];
          if (time is int && time >= 0) profile.bestTimes[difficulty] = time;
        }
      }
      final days = data['completedDays'];
      if (days is Map<String, dynamic>) {
        for (final entry in days.entries) {
          final day = DateTime.tryParse(entry.key);
          final time = entry.value;
          if (day != null && time is int && time >= 0) {
            profile.completedDays[day] = time;
          }
        }
      }
      final puzzle = data['activePuzzle'];
      final snapshot = data['activeSnapshot'];
      final day = data['activeDay'];
      final elapsed = data['elapsed'];
      final mistakes = data['mistakes'];
      final hints = data['hints'];
      if (puzzle is String) profile.activePuzzle = puzzle;
      if (snapshot is String) profile.activeSnapshot = snapshot;
      if (day is String) profile.activeDay = DateTime.tryParse(day);
      if (elapsed is int && elapsed >= 0) profile.elapsed = elapsed;
      if (mistakes is int) profile.mistakes = mistakes.clamp(0, 3);
      if (hints is int) profile.hints = hints.clamp(0, 2);
    } on Exception {
      // A profile is optional for existing puzzle saves.
    }
    return profile;
  }

  String encode() => jsonEncode({
    'settings': enabledSettings?.toList(),
    'bestTimes': {
      for (final entry in bestTimes.entries) entry.key.name: entry.value,
    },
    'completedDays': {
      for (final entry in completedDays.entries)
        entry.key.toIso8601String(): entry.value,
    },
    'activePuzzle': activePuzzle,
    'activeSnapshot': activeSnapshot,
    'activeDay': activeDay?.toIso8601String(),
    'elapsed': elapsed,
    'mistakes': mistakes,
    'hints': hints,
  });
}

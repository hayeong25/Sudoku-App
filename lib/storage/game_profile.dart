import 'dart:convert';

import '../game/game_snapshot.dart';
import '../game/puzzle_catalog.dart';
import 'game_store.dart';

final class PuzzleProgress {
  PuzzleProgress({
    this.puzzleId,
    this.fingerprint,
    this.elapsed = 0,
    this.mistakes = 0,
    this.hints = 2,
  });

  String? puzzleId;
  String? fingerprint;
  int elapsed;
  int mistakes;
  int hints;

  void _read(Map<dynamic, dynamic> data, {bool legacy = false}) {
    final puzzle = data[legacy ? 'activePuzzle' : 'puzzleId'];
    final snapshot = data[legacy ? 'activeSnapshot' : 'fingerprint'];
    final elapsed = data['elapsed'];
    final mistakes = data['mistakes'];
    final hints = data['hints'];
    if (puzzle is String) puzzleId = puzzle;
    if (snapshot is String) fingerprint = snapshot;
    if (elapsed is int && elapsed >= 0) this.elapsed = elapsed;
    if (mistakes is int) this.mistakes = mistakes.clamp(0, 3);
    if (hints is int) this.hints = hints.clamp(0, 2);
  }

  void _copyFrom(PuzzleProgress progress) {
    puzzleId = progress.puzzleId;
    fingerprint = progress.fingerprint;
    elapsed = progress.elapsed;
    mistakes = progress.mistakes;
    hints = progress.hints;
  }

  Map<String, Object?> _toJson() => {
    'puzzleId': puzzleId,
    'fingerprint': fingerprint,
    'elapsed': elapsed,
    'mistakes': mistakes,
    'hints': hints,
  };
}

final class GameProfile {
  Set<String>? enabledSettings;
  final bestTimes = <SudokuDifficulty, int>{};
  final completedDays = <DateTime, int>{};
  final classic = PuzzleProgress();
  final daily = PuzzleProgress();
  DateTime? dailyDate;
  String? dailySnapshot;
  DateTime? _legacyDay;
  String? _migrationFingerprint;
  Future<void> _writeTail = Future<void>.value();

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
      final classic = data['classic'];
      final daily = data['daily'];
      final dailyDate = data['dailyDate'];
      final dailySnapshot = data['dailySnapshot'];
      final legacyDay = data['activeDay'];
      final migrationFingerprint = data['migrationFingerprint'];
      if (classic is Map) {
        profile.classic._read(classic);
      } else {
        profile.classic._read(data, legacy: true);
      }
      if (daily is Map) profile.daily._read(daily);
      if (dailyDate is String) profile.dailyDate = DateTime.tryParse(dailyDate);
      if (dailySnapshot is String) profile.dailySnapshot = dailySnapshot;
      if (legacyDay is String)
        profile._legacyDay = DateTime.tryParse(legacyDay);
      if (migrationFingerprint is String) {
        profile._migrationFingerprint = migrationFingerprint;
      }
    } on Exception {
      // A profile is optional for existing puzzle saves.
    }
    return profile;
  }

  Future<void> write(GameProfileStore? store) => _enqueueWrite(() async {
    await store?.writeProfile(encode());
  });

  Future<void> _enqueueWrite(Future<void> Function() write) {
    final pending = _writeTail.then((_) => write());
    _writeTail = pending.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return pending;
  }

  Future<void> migrateLegacyDaily(
    GameStore classicStore,
    GameProfileStore? profileStore,
    SudokuCatalog catalog,
  ) async {
    final legacyDay = _legacyDay;
    if (profileStore == null ||
        (legacyDay == null && _migrationFingerprint == null)) {
      return;
    }

    final String? snapshot;
    try {
      snapshot = await classicStore.readSnapshot();
    } on UnreadableSaveException {
      return;
    }
    final fingerprint = snapshot == null
        ? null
        : gameSnapshotFingerprint(snapshot);
    if (_migrationFingerprint == null &&
        fingerprint != null &&
        fingerprint == classic.fingerprint) {
      dailyDate = legacyDay;
      dailySnapshot = snapshot;
      daily._copyFrom(classic);
      _migrationFingerprint = fingerprint;
    }

    final migrationFingerprint = _migrationFingerprint;
    if (migrationFingerprint != null) {
      if (fingerprint == migrationFingerprint) {
        // Save the recovery marker and Daily board before replacing Classic.
        await write(profileStore);
        await classicStore.writeSnapshot(encodeGame(catalog.newGame()));
      }
      if (classic.fingerprint == migrationFingerprint) {
        classic._copyFrom(PuzzleProgress());
      }
    }

    _legacyDay = null;
    _migrationFingerprint = null;
    try {
      await write(profileStore);
    } catch (_) {
      _legacyDay = legacyDay;
      _migrationFingerprint = migrationFingerprint;
      rethrow;
    }
  }

  String encode() => _encode(dailySnapshot, dailyDate, daily);

  String _encode(String? snapshot, DateTime? day, PuzzleProgress progress) =>
      jsonEncode({
        'settings': enabledSettings?.toList(),
        'bestTimes': {
          for (final entry in bestTimes.entries) entry.key.name: entry.value,
        },
        'completedDays': {
          for (final entry in completedDays.entries)
            entry.key.toIso8601String(): entry.value,
        },
        'classic': classic._toJson(),
        'daily': progress._toJson(),
        'dailyDate': day?.toIso8601String(),
        'dailySnapshot': snapshot,
        if (_legacyDay != null) 'activeDay': _legacyDay!.toIso8601String(),
        if (_migrationFingerprint != null)
          'migrationFingerprint': _migrationFingerprint,
      });
}

final class DailyGameStore implements GameStore {
  DailyGameStore(this._profile, this._profileStore);

  final GameProfile _profile;
  final GameProfileStore? _profileStore;

  @override
  Future<String?> readSnapshot() async {
    final snapshot = _profile.dailySnapshot;
    if ((snapshot == null) != (_profile.dailyDate == null)) {
      throw const UnreadableSaveException();
    }
    return snapshot;
  }

  @override
  Future<void> writeSnapshot(String snapshot) => _save(snapshot);

  Future<void> writeForDay(
    String snapshot,
    DateTime day, {
    PuzzleProgress? progress,
  }) {
    final nextProgress = PuzzleProgress();
    if (progress != null) nextProgress._copyFrom(progress);
    return _save(snapshot, day: day, progress: nextProgress);
  }

  @override
  Future<void> resetSnapshot(String _) =>
      _save(null, progress: PuzzleProgress());

  Future<void> _save(
    String? snapshot, {
    DateTime? day,
    PuzzleProgress? progress,
  }) => _profile._enqueueWrite(() async {
    final date = progress == null ? _profile.dailyDate : day;
    if (snapshot != null && date == null) {
      throw const UnreadableSaveException();
    }
    await _profileStore?.writeProfile(
      _profile._encode(snapshot, date, progress ?? _profile.daily),
    );
    _profile.dailySnapshot = snapshot;
    _profile.dailyDate = date;
    if (progress != null) _profile.daily._copyFrom(progress);
  });
}

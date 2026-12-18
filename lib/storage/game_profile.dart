import 'dart:convert';

import '../game/game_snapshot.dart';
import '../game/puzzle_catalog.dart';
import 'game_store.dart';

T? _readField<T>(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) return null;
  if (value is T) return value;
  throw const InvalidGameProfileException();
}

DateTime _readDay(String value) {
  final date = DateTime.tryParse(value);
  if (date == null || date.year < 1 || date.year > 9999) {
    throw const InvalidGameProfileException();
  }
  final day = DateTime(date.year, date.month, date.day);
  if (!value.startsWith(day.toIso8601String().substring(0, 10))) {
    throw const InvalidGameProfileException();
  }
  return day;
}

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

  void _read(Map<String, dynamic> data, {bool legacy = false}) {
    puzzleId = _readField<String>(data, legacy ? 'activePuzzle' : 'puzzleId');
    fingerprint = _readField<String>(
      data,
      legacy ? 'activeSnapshot' : 'fingerprint',
    );
    final elapsed = _readField<int>(data, 'elapsed') ?? 0;
    if (elapsed < 0) throw const InvalidGameProfileException();
    this.elapsed = elapsed;
    mistakes = (_readField<int>(data, 'mistakes') ?? 0).clamp(0, 3);
    hints = (_readField<int>(data, 'hints') ?? 2).clamp(0, 2);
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

final class InvalidGameProfileException implements Exception {
  const InvalidGameProfileException();
}

final class GameProfile {
  Set<String>? enabledSettings;
  final bestTimes = <SudokuDifficulty, int>{};
  final completedDays = <DateTime, int>{};
  final classic = PuzzleProgress();
  final daily = PuzzleProgress();
  DateTime? dailyDate;
  String? dailySnapshot;
  PuzzleProgress? _pendingClassic;
  DateTime? _legacyDay;
  String? _migrationFingerprint;
  Future<void> _writeTail = Future<void>.value();

  static Future<GameProfile> load(GameProfileStore? store) async {
    final profile = GameProfile();
    final Object? decoded;
    try {
      final stored = await store?.readProfile();
      if (stored == null) return profile;
      decoded = jsonDecode(stored);
    } on UnreadableSaveException {
      throw const InvalidGameProfileException();
    } on FormatException {
      throw const InvalidGameProfileException();
    }
    if (decoded is! Map<String, dynamic>) {
      throw const InvalidGameProfileException();
    }
    final data = decoded;

    final settings = _readField<List<dynamic>>(data, 'settings');
    if (settings != null) {
      final names = settings.whereType<String>().toSet();
      if (settings.any((setting) => setting is! String)) {
        throw const InvalidGameProfileException();
      }
      profile.enabledSettings = names;
    }
    final times = _readField<Map<String, dynamic>>(data, 'bestTimes');
    if (times != null) {
      for (final difficulty in SudokuDifficulty.values) {
        final time = _readField<int>(times, difficulty.name);
        if (time == null) continue;
        if (time < 0) throw const InvalidGameProfileException();
        profile.bestTimes[difficulty] = time;
      }
    }
    final days = _readField<Map<String, dynamic>>(data, 'completedDays');
    if (days != null) {
      for (final entry in days.entries) {
        final time = entry.value;
        if (time is! int || time < 0) {
          throw const InvalidGameProfileException();
        }
        profile.completedDays[_readDay(entry.key)] = time;
      }
    }
    final classic = _readField<Map<String, dynamic>>(data, 'classic');
    final pendingClassic = _readField<Map<String, dynamic>>(
      data,
      'pendingClassic',
    );
    final daily = _readField<Map<String, dynamic>>(data, 'daily');
    final dailyDate = _readField<String>(data, 'dailyDate');
    final legacyDay = _readField<String>(data, 'activeDay');
    if (classic != null) {
      profile.classic._read(classic);
    } else {
      profile.classic._read(data, legacy: true);
    }
    if (pendingClassic != null) {
      final pending = PuzzleProgress().._read(pendingClassic);
      if (pending.fingerprint == null) {
        throw const InvalidGameProfileException();
      }
      profile._pendingClassic = pending;
    }
    if (daily != null) profile.daily._read(daily);
    if (dailyDate != null) profile.dailyDate = _readDay(dailyDate);
    profile.dailySnapshot = _readField<String>(data, 'dailySnapshot');
    if (legacyDay != null) profile._legacyDay = _readDay(legacyDay);
    profile._migrationFingerprint = _readField<String>(
      data,
      'migrationFingerprint',
    );
    return profile;
  }

  Future<void> write(GameProfileStore? store) => _enqueueWrite(() async {
    await store?.writeProfile(encode());
  });

  bool resolveClassicProgress(String? fingerprint) {
    final pending = _pendingClassic;
    if (pending == null) return false;
    if (pending.fingerprint == fingerprint) {
      classic._copyFrom(pending.puzzleId == null ? PuzzleProgress() : pending);
    }
    _pendingClassic = null;
    return true;
  }

  Future<void> writeClassicSnapshot(
    GameStore boardStore,
    GameProfileStore? profileStore,
    String snapshot, {
    required PuzzleProgress? progress,
  }) {
    final pending = PuzzleProgress(
      puzzleId: progress?.puzzleId,
      fingerprint: gameSnapshotFingerprint(snapshot),
      elapsed: progress?.elapsed ?? 0,
      mistakes: progress?.mistakes ?? 0,
      hints: progress?.hints ?? 2,
    );
    return _enqueueWrite(() async {
      // Preserve both versions until the board write has finished.
      await profileStore?.writeProfile(
        _encode(dailySnapshot, dailyDate, daily, pendingClassic: pending),
      );
      _pendingClassic = pending;
      if (progress == null) {
        await boardStore.resetSnapshot(snapshot);
      } else {
        await boardStore.writeSnapshot(snapshot);
      }
      resolveClassicProgress(pending.fingerprint);
    });
  }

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
        snapshot != null &&
        legacyDay != null &&
        dailySnapshot == null &&
        dailyDate == null &&
        fingerprint == classic.fingerprint &&
        decodeGame(snapshot, catalog)?.puzzleId == catalog.dailyId(legacyDay)) {
      dailyDate = legacyDay;
      dailySnapshot = snapshot;
      daily._copyFrom(classic);
      _migrationFingerprint = fingerprint;
    }

    final migrationFingerprint = _migrationFingerprint;
    final savedDay = dailyDate;
    final savedDaily = dailySnapshot;
    if (migrationFingerprint != null &&
        savedDay != null &&
        savedDaily != null &&
        gameSnapshotFingerprint(savedDaily) == migrationFingerprint &&
        decodeGame(savedDaily, catalog)?.puzzleId ==
            catalog.dailyId(savedDay)) {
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

  String encode() =>
      _encode(dailySnapshot, dailyDate, daily, pendingClassic: _pendingClassic);

  String _encode(
    String? snapshot,
    DateTime? day,
    PuzzleProgress progress, {
    required PuzzleProgress? pendingClassic,
  }) => jsonEncode({
    'settings': enabledSettings?.toList(),
    'bestTimes': {
      for (final entry in bestTimes.entries) entry.key.name: entry.value,
    },
    'completedDays': {
      for (final entry in completedDays.entries)
        entry.key.toIso8601String(): entry.value,
    },
    'classic': classic._toJson(),
    if (pendingClassic != null) 'pendingClassic': pendingClassic._toJson(),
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
      _profile._encode(
        snapshot,
        date,
        progress ?? _profile.daily,
        pendingClassic: _profile._pendingClassic,
      ),
    );
    _profile.dailySnapshot = snapshot;
    _profile.dailyDate = date;
    if (progress != null) _profile.daily._copyFrom(progress);
  });
}

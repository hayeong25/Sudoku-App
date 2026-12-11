import 'dart:async';

import 'package:flutter/foundation.dart'
    show
        LicenseEntryWithLineBreaks,
        LicenseRegistry,
        TargetPlatform,
        defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'game/game_snapshot.dart';
import 'game/puzzle_catalog.dart';
import 'storage/game_profile.dart';
import 'storage/game_store.dart';
import 'ui/stitch_home.dart';
import 'ui/stitch_secondary.dart';
import 'ui/storage_screen.dart';
import 'ui/sudoku_dialogs.dart';
import 'ui/sudoku_screen.dart';
import 'ui/sudoku_viewport.dart';

const _appVersion = 'v0.2.0';
const _fontLicenses = {
  'Unbounded': 'Unbounded-OFL.txt',
  'Noto Sans KR': 'NotoSansKR-OFL.txt',
  'JetBrains Mono': 'JetBrainsMono-OFL.txt',
};

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in _fontLicenses.entries) {
      yield LicenseEntryWithLineBreaks([
        font.key,
      ], await rootBundle.loadString('assets/fonts/${font.value}'));
    }
    yield LicenseEntryWithLineBreaks(const [
      'Material Icons',
    ], await rootBundle.loadString('assets/material_icons_notice.txt'));
    if (defaultTargetPlatform == TargetPlatform.android) {
      yield LicenseEntryWithLineBreaks(
        const ['Android runtime dependencies'],
        await rootBundle.loadString(
          'app/src/main/assets/third-party-licenses.txt',
        ),
      );
    }
  });
  runApp(const SudokuApp());
}

class SudokuApp extends StatefulWidget {
  const SudokuApp({
    super.key,
    this.catalog,
    this.store = const PlatformGameStore(),
  });

  final SudokuCatalog? catalog;
  final GameStore store;

  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> {
  late Future<({SudokuCatalog catalog, GameProfile profile})> _data;
  late final Timer _entryTimer;
  bool _showEntry = true;

  GameProfileStore? get _profileStore {
    final store = widget.store;
    return store is GameProfileStore ? store as GameProfileStore : null;
  }

  @override
  void initState() {
    super.initState();
    _data = _loadData();
    _entryTimer = Timer(const Duration(milliseconds: 1500), _finishEntry);
  }

  void _finishEntry() {
    _entryTimer.cancel();
    setState(() => _showEntry = false);
  }

  Future<({SudokuCatalog catalog, GameProfile profile})> _loadData() async {
    final loadingProfile = GameProfile.load(_profileStore);
    final catalog = widget.catalog ?? await SudokuCatalog.load();
    final profile = await loadingProfile;
    await profile.migrateLegacyDaily(widget.store, _profileStore, catalog);
    return (catalog: catalog, profile: profile);
  }

  @override
  void dispose() {
    _entryTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cellbirch',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: child!,
      ),
      home: FutureBuilder<({SudokuCatalog catalog, GameProfile profile})>(
        future: _data,
        builder: (context, result) {
          final data = result.data;
          if (data != null) {
            return _SudokuHome(
              catalog: data.catalog,
              store: widget.store,
              profileStore: _profileStore,
              profile: data.profile,
              entry: _showEntry ? _entryScreen() : null,
            );
          }
          if (_showEntry) {
            return Scaffold(body: SudokuViewport(child: _entryScreen()));
          }
          return Scaffold(
            body: SudokuViewport(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: result.hasError
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Your puzzle could not be loaded.'),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _data = _loadData()),
                              child: const Text('Try again'),
                            ),
                          ],
                        )
                      : Semantics(
                          liveRegion: true,
                          child: const Text('Loading your puzzle…'),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _entryScreen() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _finishEntry,
    child: const StitchEntryScreen(version: _appVersion),
  );

  static final _theme = ThemeData(
    fontFamily: 'Noto Sans KR',
    scaffoldBackgroundColor: const Color(0xFF181B20),
    colorScheme:
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF6FD0A8),
          brightness: Brightness.dark,
        ).copyWith(
          primary: const Color(0xFF6FD0A8),
          onPrimary: const Color(0xFF111B16),
          primaryContainer: const Color(0xFF1F3B2F),
          onPrimaryContainer: const Color(0xFFA8E8CD),
          surface: const Color(0xFF181B20),
          onSurface: const Color(0xFFEAE7DF),
          surfaceContainerLow: const Color(0xFF1E2228),
          surfaceContainer: const Color(0xFF232830),
          surfaceContainerHigh: const Color(0xFF2B313B),
          surfaceContainerHighest: const Color(0xFF353C48),
          onSurfaceVariant: const Color(0xFFA6ABB4),
          outline: const Color(0xFF606772),
          outlineVariant: const Color(0xFF323844),
          error: const Color(0xFFE87C75),
          onError: const Color(0xFF2B0D0B),
          errorContainer: const Color(0xFF4A1C1A),
          onErrorContainer: const Color(0xFFFAD2CF),
        ),
  );
}

class _SudokuHome extends StatefulWidget {
  const _SudokuHome({
    required this.catalog,
    required this.store,
    required this.profileStore,
    required this.profile,
    required this.entry,
  });

  final SudokuCatalog catalog;
  final GameStore store;
  final GameProfileStore? profileStore;
  final GameProfile profile;
  final Widget? entry;

  @override
  State<_SudokuHome> createState() => _SudokuHomeState();
}

class _PuzzleSession {
  _PuzzleSession(this.controller, this.progress);

  final GameController controller;
  final PuzzleProgress progress;
  final clock = Stopwatch();
  SudokuState previous = const SudokuState();
  PuzzleReplacement? scheduledReplacement;
  int elapsedBase = 0;
  int lastSavedSecond = 0;

  int get elapsed => elapsedBase + clock.elapsed.inSeconds;
}

class _SudokuHomeState extends State<_SudokuHome> with WidgetsBindingObserver {
  late final _PuzzleSession _classic;
  late final _PuzzleSession _daily;
  late final Listenable _slotChanges;
  late _PuzzleSession _active;
  late final Set<StitchSetting> _enabled;
  Timer? _ticker;
  bool _foreground = true;
  bool _showResult = false;
  bool _choosing = false;
  bool _showStorage = true;

  GameProfile get _profile => widget.profile;
  GameController get _controller => _active.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final savedSettings = _profile.enabledSettings;
    _enabled = savedSettings == null
        ? {
            StitchSetting.autoCheck,
            StitchSetting.highlightSame,
            StitchSetting.autoClearNotes,
            StitchSetting.haptics,
          }
        : StitchSetting.values
              .where((setting) => savedSettings.contains(setting.name))
              .toSet();
    _classic = _createSlot(widget.store, _profile.classic);
    final dailyStore = DailyGameStore(_profile, widget.profileStore);
    _daily = _createSlot(dailyStore, _profile.daily, dailyStore: dailyStore);
    _active = _classic;
    _slotChanges = Listenable.merge([_classic.controller, _daily.controller]);
    _applySettings();
  }

  _PuzzleSession _createSlot(
    GameStore store,
    PuzzleProgress progress, {
    DailyGameStore? dailyStore,
  }) {
    late final _PuzzleSession slot;
    slot = _PuzzleSession(
      GameController(
        catalog: widget.catalog,
        store: store,
        restoredSnapshot: progress.fingerprint,
        restoredMistakes: progress.mistakes,
        restoredHints: progress.hints,
        restoredDay: dailyStore == null ? null : _profile.dailyDate,
        persistSnapshot: dailyStore == null
            ? null
            : (snapshot, next) => dailyStore.writeForDay(
                snapshot,
                next.day!,
                progress: PuzzleProgress(
                  puzzleId: next.game!.puzzleId,
                  fingerprint: gameSnapshotFingerprint(snapshot),
                  elapsed: next.session == slot.controller.state.session
                      ? slot.elapsed
                      : 0,
                  mistakes: next.mistakes,
                  hints: next.hints,
                ),
              ),
      ),
      progress,
    );
    slot.controller.addListener(() => _gameChanged(slot));
    return slot;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _classic.controller.dispose();
    _daily.controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && _controller.state.showingGame)
      _controller.paused = true;
    _syncClock();
    if (!_foreground) _saveProgress(_active);
    setState(() {});
  }

  void _applySettings() {
    for (final slot in [_classic, _daily]) {
      slot.controller.autoCheck = _enabled.contains(StitchSetting.autoCheck);
      slot.controller.autoClearNotes = _enabled.contains(
        StitchSetting.autoClearNotes,
      );
    }
  }

  void _syncClock() {
    final state = _controller.state;
    final shouldRun =
        _foreground &&
        _showStorage &&
        state.showingGame &&
        !state.storageError &&
        !state.replacingPuzzle &&
        state.game?.isComplete == false &&
        state.mistakes < 3 &&
        !_controller.paused;
    final slot = _active;
    if (shouldRun && !slot.clock.isRunning) {
      slot.clock.start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (slot.elapsed - slot.lastSavedSecond >= 5) _saveProgress(slot);
        if (_enabled.contains(StitchSetting.timer)) setState(() {});
      });
    } else if (!shouldRun) {
      slot.clock.stop();
      _ticker?.cancel();
    }
  }

  void _gameChanged(_PuzzleSession slot) {
    final state = slot.controller.state;
    final previous = slot.previous;
    final active = identical(slot, _active);
    slot.previous = state;
    final game = state.game;
    if (game != null && !state.storageError && !state.replacingPuzzle) {
      if (state.session != previous.session) {
        slot.clock
          ..stop()
          ..reset();
        slot.elapsedBase = 0;
        slot.lastSavedSecond = 0;
        if (active) _showResult = false;
        slot.controller.paused = false;
      } else if (previous.game == null &&
          (gameSnapshotFingerprint(encodeGame(game)) ==
                  slot.progress.fingerprint ||
              (game.isComplete && game.puzzleId == slot.progress.puzzleId))) {
        slot.elapsedBase = slot.progress.elapsed;
        slot.lastSavedSecond = slot.elapsedBase;
      }
      if (game.isComplete &&
          previous.game?.isComplete != true &&
          (state.showingGame || slot.progress.puzzleId == game.puzzleId)) {
        slot.clock.stop();
        final day = state.day;
        if (day != null) {
          final best = _profile.completedDays[day];
          if (best == null || slot.elapsed < best)
            _profile.completedDays[day] = slot.elapsed;
        } else {
          final difficulty = _difficultyFor(game.puzzleId);
          final best = _profile.bestTimes[difficulty];
          if (best == null || slot.elapsed < best)
            _profile.bestTimes[difficulty] = slot.elapsed;
        }
      }
      if (active &&
          state.showingGame &&
          previous.showingGame &&
          !previous.replacingPuzzle &&
          (state.selectedCell != previous.selectedCell ||
              game != previous.game)) {
        if (_enabled.contains(StitchSetting.haptics))
          unawaited(HapticFeedback.selectionClick());
        if (_enabled.contains(StitchSetting.sound))
          unawaited(SystemSound.play(SystemSoundType.click));
      }
      if (state.session != previous.session ||
          game != previous.game ||
          state.showingGame != previous.showingGame) {
        _saveProgress(slot);
      }
    }
    if (active) {
      _syncClock();
      _scheduleReplacement(slot);
    }
  }

  void _saveProgress(_PuzzleSession slot) {
    final state = slot.controller.state;
    final game = state.game;
    if (game == null || state.storageError || state.replacingPuzzle) return;
    final active = state.canContinue;
    slot.progress
      ..puzzleId = active ? game.puzzleId : null
      ..fingerprint = active ? gameSnapshotFingerprint(encodeGame(game)) : null
      ..elapsed = active ? slot.elapsed : 0
      ..mistakes = active ? state.mistakes : 0
      ..hints = active ? state.hints : 2;
    slot.lastSavedSecond = slot.elapsed;
    _saveProfile();
  }

  void _saveProfile() {
    unawaited(
      _profile.write(widget.profileStore).catchError((Object error) {
        debugPrint('Could not save the game profile: $error');
      }),
    );
  }

  Future<void> _choosePuzzle(
    _PuzzleSession slot,
    SudokuDifficulty difficulty, {
    DateTime? day,
    bool retry = false,
  }) async {
    if (_choosing) return;
    _choosing = true;
    try {
      final controller = slot.controller;
      await controller.ready;
      if (!mounted) return;
      final shown = controller.state;
      final game = shown.game;
      if (shown.storageError) {
        _activate(slot);
        return;
      }
      if (game == null || shown.replacingPuzzle) return;
      if (!retry && day != null && day == shown.day && shown.canContinue) {
        _activate(slot);
        await controller.continueGame(shown.session);
        return;
      }
      final nextId = retry
          ? game.puzzleId
          : day == null
          ? widget.catalog.nextId(difficulty, game.puzzleId)
          : _dailyPuzzle(day);
      if (shown.canContinue && !retry) {
        final accepted = await showStitchDiscardDialog(
          context,
          currentLevel: _puzzleTitle(game.puzzleId, shown.day),
          updated: false,
          anchorPoint: sudokuDialogAnchor(context),
        );
        if (!mounted || accepted != true) return;
      }
      _activate(slot);
      await controller.newGame(
        game,
        session: shown.session,
        nextPuzzleId: nextId,
        day: day,
      );
    } finally {
      _choosing = false;
    }
  }

  void _activate(_PuzzleSession slot) {
    _active.clock.stop();
    _ticker?.cancel();
    setState(() {
      _active = slot;
      _showResult = false;
      _showStorage = true;
    });
  }

  String _dailyPuzzle(DateTime day) {
    final date = DateTime.utc(day.year, day.month, day.day);
    final index = date.difference(DateTime.utc(2026)).inDays % 100 + 1;
    return 'hard-${index.toString().padLeft(3, '0')}';
  }

  void _scheduleReplacement(_PuzzleSession slot) {
    final controller = slot.controller;
    final state = controller.state;
    final replacement = state.puzzleReplacement;
    if (replacement == null ||
        identical(replacement, slot.scheduledReplacement)) {
      return;
    }
    slot.scheduledReplacement = replacement;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !identical(controller.state.puzzleReplacement, replacement)) {
        return;
      }
      final accepted = await showStitchDiscardDialog(
        context,
        currentLevel: _puzzleTitle(replacement.expected.puzzleId, state.day),
        updated: true,
        anchorPoint: sudokuDialogAnchor(context),
      );
      if (!mounted) return;
      if (accepted == true) {
        await controller.confirmPuzzleReplacement(replacement, state.session);
      } else {
        await controller.dismissPuzzleReplacement(replacement, state.session);
      }
    });
  }

  Future<void> _showReset() async {
    final accepted = await showResetDialog(
      context,
      anchorPoint: sudokuDialogAnchor(context),
    );
    if (mounted && accepted == true) {
      await _controller.resetUnreadable();
    }
  }

  Future<void> _showPrivacy() =>
      showPrivacyDialog(context, anchorPoint: sudokuDialogAnchor(context));

  void _openStats() => _openPage(
    (onBack) => StitchStatsScreen(
      bestTimes: _profile.bestTimes.map(
        (difficulty, seconds) => MapEntry(difficulty, _timeLabel(seconds)),
      ),
      onBack: onBack,
    ),
  );

  void _openSettings() => _openPage(
    (onBack) => StatefulBuilder(
      builder: (context, setPageState) => StitchSettingsScreen(
        version: _appVersion,
        enabled: _enabled,
        onToggle: (setting) {
          setPageState(() {
            if (!_enabled.remove(setting)) _enabled.add(setting);
            _profile.enabledSettings = _enabled
                .map((item) => item.name)
                .toSet();
            _applySettings();
            _saveProfile();
          });
        },
        onResetStats: () {
          setState(() {
            _profile.bestTimes.clear();
            _profile.completedDays.clear();
            _saveProfile();
          });
        },
        onBack: onBack,
        onPrivacy: () => showPrivacyDialog(
          context,
          anchorPoint: sudokuDialogAnchor(context),
        ),
      ),
    ),
  );

  void _openPage(Widget Function(VoidCallback) page) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          body: SudokuViewport(child: page(() => Navigator.of(context).pop())),
        ),
      ),
    );
  }

  void _goHome(int session) {
    _controller.paused = false;
    setState(() => _showResult = false);
    unawaited(_controller.showEntry(session));
  }

  void _togglePause(bool paused) {
    setState(() => _controller.paused = paused);
    _syncClock();
    if (paused) _saveProgress(_active);
  }

  String _levelLabel(String id, DateTime? day) =>
      day == null ? difficultyLabel(_difficultyFor(id)) : 'Daily';

  String _puzzleNumber(String id, DateTime? day) {
    return day == null
        ? '#${id.split('-').last}'
        : MaterialLocalizations.of(context)
              .formatShortMonthDay(day)
              .toUpperCase();
  }

  String _puzzleTitle(String id, DateTime? day) =>
      '${_levelLabel(id, day)} · ${_puzzleNumber(id, day)}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _slotChanges,
    builder: (context, child) {
      final state = _controller.state;
      final game = state.game;
      final play =
          _showStorage &&
          state.showingGame &&
          game != null &&
          !state.storageError &&
          !state.replacingPuzzle;
      final Widget screen;
      final entry = widget.entry;
      if (entry != null) {
        screen = entry;
      } else if (_showStorage &&
          (state.storageError || game == null || state.replacingPuzzle)) {
        screen = StorageScreen(
          state: state,
          onRetry: _controller.retry,
          onReset: _showReset,
          onShowPrivacy: _showPrivacy,
          onHome: state.storageError
              ? () => setState(() => _showStorage = false)
              : null,
        );
      } else if (play && _showResult) {
        screen = StitchCompleteScreen(
          level: _levelLabel(game.puzzleId, state.day),
          puzzle: _puzzleNumber(game.puzzleId, state.day),
          time: _timeLabel(_active.elapsed),
          onNext: () => _choosePuzzle(_classic, _difficultyFor(game.puzzleId)),
          onHome: () => _goHome(state.session),
        );
      } else if (play) {
        screen = SudokuScreen(
          state: state,
          controller: _controller,
          onBack: () => _goHome(state.session),
          levelLabel: _levelLabel(game.puzzleId, state.day),
          puzzleLabel: _puzzleNumber(game.puzzleId, state.day),
          elapsed: _timeLabel(_active.elapsed),
          mistakes: state.mistakes,
          hints: state.hints,
          paused: _controller.paused,
          showTimer: _enabled.contains(StitchSetting.timer),
          highlightSame: _enabled.contains(StitchSetting.highlightSame),
          autoCheck: _controller.autoCheck,
          wrongCells: _controller.wrongCells,
          onPause: () => _togglePause(true),
          onResume: () => _togglePause(false),
          onHint: () => _controller.hint(state.session),
          onRetry: () => _choosePuzzle(
            _active,
            _difficultyFor(game.puzzleId),
            day: state.day,
            retry: true,
          ),
          onViewResult: () => setState(() => _showResult = true),
        );
      } else {
        final classic = _classic.controller.state;
        final daily = _daily.controller.state;
        final classicGame = classic.game;
        screen = StitchHomeScreen(
          canContinue: classic.canContinue && !classic.storageError,
          currentLevel: classicGame == null
              ? ''
              : _puzzleTitle(classicGame.puzzleId, null),
          currentTime: _timeLabel(_classic.elapsed),
          currentFill:
              classicGame?.values.where((value) => value != 0).length ?? 0,
          completedDays: _profile.completedDays.map(
            (day, seconds) => MapEntry(day, _timeLabel(seconds)),
          ),
          currentDaily: daily.canContinue && !daily.storageError
              ? daily.day
              : null,
          onContinue: () {
            _activate(_classic);
            _classic.controller.continueGame(classic.session);
          },
          onPlay: (difficulty) => _choosePuzzle(_classic, difficulty),
          onDaily: (day) =>
              _choosePuzzle(_daily, SudokuDifficulty.hard, day: day),
          onStats: _openStats,
          onSettings: _openSettings,
        );
      }

      return PopScope<void>(
        canPop: !play,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && play) _goHome(state.session);
        },
        child: Scaffold(body: SudokuViewport(child: screen)),
      );
    },
  );
}

SudokuDifficulty _difficultyFor(String puzzleId) =>
    switch (puzzleId.split('-').first) {
      'easy' => SudokuDifficulty.easy,
      'hard' => SudokuDifficulty.hard,
      _ => SudokuDifficulty.medium,
    };

String _timeLabel(int seconds) {
  final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
  final remainder = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$remainder';
}

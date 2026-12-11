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
    _entryTimer = Timer(const Duration(milliseconds: 1500), () {
      setState(() => _showEntry = false);
    });
  }

  Future<({SudokuCatalog catalog, GameProfile profile})> _loadData() async {
    final profile = GameProfile.load(_profileStore);
    return (
      catalog: widget.catalog ?? await SudokuCatalog.load(),
      profile: await profile,
    );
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
              showEntry: _showEntry,
            );
          }
          if (_showEntry) {
            return const Scaffold(
              body: SudokuViewport(
                child: StitchEntryScreen(version: _appVersion),
              ),
            );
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
    required this.showEntry,
  });

  final SudokuCatalog catalog;
  final GameStore store;
  final GameProfileStore? profileStore;
  final GameProfile profile;
  final bool showEntry;

  @override
  State<_SudokuHome> createState() => _SudokuHomeState();
}

class _SudokuHomeState extends State<_SudokuHome> with WidgetsBindingObserver {
  late final GameController _controller;
  final _clock = Stopwatch();
  late final Set<StitchSetting> _enabled;
  Timer? _ticker;
  var _elapsedBase = 0;
  var _lastSavedSecond = 0;
  bool _foreground = true;
  bool _showResult = false;
  bool _choosing = false;
  DateTime? _activeDay;
  DateTime? _nextDay;
  SudokuState _previous = const SudokuState();
  PuzzleReplacement? _scheduledReplacement;

  GameProfile get _profile => widget.profile;
  int get _elapsed => _elapsedBase + _clock.elapsed.inSeconds;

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
    _controller = GameController(
      catalog: widget.catalog,
      store: widget.store,
      restoredSnapshot: _profile.activeSnapshot,
      restoredMistakes: _profile.mistakes,
      restoredHints: _profile.hints,
    )..addListener(_gameChanged);
    _applySettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _controller
      ..removeListener(_gameChanged)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && _controller.state.showingGame)
      _controller.paused = true;
    _syncClock();
    if (!_foreground) _saveProgress();
    setState(() {});
  }

  void _applySettings() {
    _controller.autoCheck = _enabled.contains(StitchSetting.autoCheck);
    _controller.autoClearNotes = _enabled.contains(
      StitchSetting.autoClearNotes,
    );
  }

  void _syncClock() {
    final state = _controller.state;
    final shouldRun =
        _foreground &&
        state.showingGame &&
        !state.storageError &&
        !state.replacingPuzzle &&
        state.game?.isComplete == false &&
        state.mistakes < 3 &&
        !_controller.paused;
    if (shouldRun && !_clock.isRunning) {
      _clock.start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_elapsed - _lastSavedSecond >= 5) _saveProgress();
        if (_enabled.contains(StitchSetting.timer)) setState(() {});
      });
    } else if (!shouldRun) {
      _clock.stop();
      _ticker?.cancel();
    }
  }

  void _gameChanged() {
    final state = _controller.state;
    final previous = _previous;
    _previous = state;
    final game = state.game;
    if (game != null && !state.storageError && !state.replacingPuzzle) {
      if (state.session != previous.session) {
        _clock.stop();
        _clock.reset();
        _elapsedBase = 0;
        _lastSavedSecond = 0;
        _showResult = false;
        _controller.paused = false;
        _activeDay = state.started ? _nextDay : null;
        _nextDay = null;
      } else if (previous.game == null &&
          (state.started ||
              (game.isComplete && game.puzzleId == _profile.activePuzzle))) {
        _activeDay = _profile.activeDay;
        _elapsedBase = _profile.elapsed;
        _lastSavedSecond = _elapsedBase;
      }
      if (game.isComplete &&
          previous.game?.isComplete != true &&
          (state.showingGame || _profile.activePuzzle == game.puzzleId)) {
        _clock.stop();
        final day = _activeDay;
        if (day != null) {
          final best = _profile.completedDays[day];
          if (best == null || _elapsed < best)
            _profile.completedDays[day] = _elapsed;
        } else {
          final difficulty = _difficultyFor(game.puzzleId);
          final best = _profile.bestTimes[difficulty];
          if (best == null || _elapsed < best)
            _profile.bestTimes[difficulty] = _elapsed;
        }
      }
      if (state.showingGame &&
          previous.showingGame &&
          !previous.replacingPuzzle &&
          (state.selectedCell != previous.selectedCell ||
              game != previous.game)) {
        if (_enabled.contains(StitchSetting.haptics))
          unawaited(HapticFeedback.selectionClick());
        if (_enabled.contains(StitchSetting.sound))
          unawaited(SystemSound.play(SystemSoundType.click));
      }
      if (game != previous.game || state.showingGame != previous.showingGame)
        _saveProgress();
    }
    _syncClock();
    _scheduleReplacement();
  }

  void _saveProgress() {
    final state = _controller.state;
    final game = state.game;
    if (game == null || state.storageError || state.replacingPuzzle) return;
    final active = state.canContinue;
    _profile
      ..activePuzzle = active ? game.puzzleId : null
      ..activeSnapshot = active
          ? gameSnapshotFingerprint(encodeGame(game))
          : null
      ..activeDay = active ? _activeDay : null
      ..elapsed = active ? _elapsed : 0
      ..mistakes = active ? state.mistakes : 0
      ..hints = active ? state.hints : 2;
    _lastSavedSecond = _elapsed;
    _saveProfile();
  }

  void _saveProfile() {
    final store = widget.profileStore;
    if (store == null) return;
    unawaited(
      store.writeProfile(_profile.encode()).catchError((Object error) {
        debugPrint('Could not save the game profile: $error');
      }),
    );
  }

  Future<void> _choosePuzzle(
    SudokuDifficulty difficulty,
    SudokuState shown, {
    DateTime? day,
    bool retry = false,
  }) async {
    final game = shown.game;
    if (game == null ||
        shown.storageError ||
        shown.replacingPuzzle ||
        _choosing)
      return;
    if (!retry && day != null && day == _activeDay && shown.canContinue) {
      await _controller.continueGame(shown.session);
      return;
    }
    final nextId = retry
        ? game.puzzleId
        : day == null
        ? widget.catalog.nextId(difficulty, game.puzzleId)
        : _dailyPuzzle(day);

    _choosing = true;
    try {
      if (shown.canContinue && !retry) {
        final accepted = await showStitchDiscardDialog(
          context,
          currentLevel: _puzzleTitle(game.puzzleId),
          updated: false,
          anchorPoint: sudokuDialogAnchor(context),
        );
        if (!mounted || accepted != true) return;
      }
      _nextDay = day;
      await _controller.newGame(
        game,
        session: shown.session,
        nextPuzzleId: nextId,
      );
    } finally {
      _choosing = false;
    }
  }

  String _dailyPuzzle(DateTime day) {
    final date = DateTime.utc(day.year, day.month, day.day);
    final index = date.difference(DateTime.utc(2026)).inDays % 100 + 1;
    return 'hard-${index.toString().padLeft(3, '0')}';
  }

  void _scheduleReplacement() {
    final state = _controller.state;
    final replacement = state.puzzleReplacement;
    if (replacement == null || identical(replacement, _scheduledReplacement)) {
      return;
    }
    _scheduledReplacement = replacement;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !identical(_controller.state.puzzleReplacement, replacement)) {
        return;
      }
      final accepted = await showStitchDiscardDialog(
        context,
        currentLevel: _puzzleTitle(replacement.expected.puzzleId),
        updated: true,
        anchorPoint: sudokuDialogAnchor(context),
      );
      if (!mounted) return;
      if (accepted == true) {
        await _controller.confirmPuzzleReplacement(replacement, state.session);
      } else {
        _nextDay = null;
        await _controller.dismissPuzzleReplacement(replacement, state.session);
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
    if (paused) _saveProgress();
  }

  String _levelLabel(String id) =>
      _activeDay == null ? difficultyLabel(_difficultyFor(id)) : 'Daily';

  String _puzzleNumber(String id) {
    final day = _activeDay;
    return day == null
        ? '#${id.split('-').last}'
        : MaterialLocalizations.of(context)
              .formatShortMonthDay(day)
              .toUpperCase();
  }

  String _puzzleTitle(String id) => '${_levelLabel(id)} · ${_puzzleNumber(id)}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, child) {
      final state = _controller.state;
      final game = state.game;
      final play =
          state.showingGame && !state.storageError && !state.replacingPuzzle;
      final Widget screen;
      if (widget.showEntry) {
        screen = const StitchEntryScreen(version: _appVersion);
      } else if (state.storageError || game == null || state.replacingPuzzle) {
        screen = StorageScreen(
          state: state,
          onRetry: _controller.retry,
          onReset: _showReset,
          onShowPrivacy: _showPrivacy,
        );
      } else if (play && _showResult) {
        screen = StitchCompleteScreen(
          level: _levelLabel(game.puzzleId),
          puzzle: _puzzleNumber(game.puzzleId),
          time: _timeLabel(_elapsed),
          onNext: () => _choosePuzzle(_difficultyFor(game.puzzleId), state),
          onHome: () => _goHome(state.session),
        );
      } else if (play) {
        screen = SudokuScreen(
          state: state,
          controller: _controller,
          onBack: () => _goHome(state.session),
          levelLabel: _levelLabel(game.puzzleId),
          puzzleLabel: _puzzleNumber(game.puzzleId),
          elapsed: _timeLabel(_elapsed),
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
            _difficultyFor(game.puzzleId),
            state,
            day: _activeDay,
            retry: true,
          ),
          onViewResult: () => setState(() => _showResult = true),
        );
      } else {
        screen = StitchHomeScreen(
          canContinue: state.canContinue,
          currentLevel: _puzzleTitle(game.puzzleId),
          currentTime: _timeLabel(_elapsed),
          currentFill: game.values.where((value) => value != 0).length,
          completedDays: _profile.completedDays.map(
            (day, seconds) => MapEntry(day, _timeLabel(seconds)),
          ),
          currentDaily: state.canContinue ? _activeDay : null,
          onContinue: () => _controller.continueGame(state.session),
          onPlay: (difficulty) => _choosePuzzle(difficulty, state),
          onDaily: (day) =>
              _choosePuzzle(SudokuDifficulty.hard, state, day: day),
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

import 'package:flutter/foundation.dart'
    show
        LicenseEntryWithLineBreaks,
        LicenseRegistry,
        TargetPlatform,
        defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'game/game_controller.dart';
import 'game/puzzle_catalog.dart';
import 'storage/game_store.dart';
import 'ui/entry_screen.dart';
import 'ui/sudoku_dialogs.dart';
import 'ui/sudoku_screen.dart';
import 'ui/sudoku_viewport.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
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
  late Future<SudokuCatalog> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = _loadCatalog();
  }

  Future<SudokuCatalog> _loadCatalog() {
    final catalog = widget.catalog;
    return catalog == null ? SudokuCatalog.load() : Future.value(catalog);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sudoku',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final base = dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: base.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: child!,
        );
      },
      home: FutureBuilder<SudokuCatalog>(
        future: _catalog,
        builder: (context, result) {
          final catalog = result.data;
          if (catalog != null) {
            return _SudokuHome(catalog: catalog, store: widget.store);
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
                                  setState(() => _catalog = _loadCatalog()),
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

  ThemeData _theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF3B4E87),
          brightness: brightness,
        ).copyWith(
          primary: Color(isDark ? 0xFFB9C8FF : 0xFF3B4E87),
          surface: Color(isDark ? 0xFF1A1E2A : 0xFFFFFEFB),
          onSurface: Color(isDark ? 0xFFE9EAF3 : 0xFF202539),
          outline: Color(isDark ? 0xFFA6AFC6 : 0xFF676F86),
          outlineVariant: Color(isDark ? 0xFF5B647B : 0xFFABB2C5),
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: Color(isDark ? 0xFF111520 : 0xFFF7F6F0),
    );
  }
}

class _SudokuHome extends StatefulWidget {
  const _SudokuHome({required this.catalog, required this.store});

  final SudokuCatalog catalog;
  final GameStore store;

  @override
  State<_SudokuHome> createState() => _SudokuHomeState();
}

class _SudokuHomeState extends State<_SudokuHome> {
  late final GameController _controller;
  PuzzleReplacement? _scheduledReplacement;

  @override
  void initState() {
    super.initState();
    _controller = GameController(catalog: widget.catalog, store: widget.store)
      ..addListener(_scheduleReplacement);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_scheduleReplacement)
      ..dispose();
    super.dispose();
  }

  Future<void> _choosePuzzle(
    SudokuDifficulty difficulty,
    SudokuState shown,
  ) async {
    final game = shown.game;
    if (game == null || shown.storageError) return;
    final nextId = widget.catalog.nextId(difficulty, game.puzzleId);

    if (shown.canContinue) {
      final accepted = await showDiscardDialog(
        context,
        updated: false,
        anchorPoint: sudokuDialogAnchor(context),
      );
      if (!mounted || accepted != true) return;
    }
    await _controller.newGame(
      game,
      session: shown.session,
      nextPuzzleId: nextId,
    );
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
      final accepted = await showDiscardDialog(
        context,
        updated: true,
        anchorPoint: sudokuDialogAnchor(context),
      );
      if (!mounted) return;
      if (accepted == true) {
        await _controller.confirmPuzzleReplacement(replacement, state.session);
      } else {
        await _controller.dismissPuzzleReplacement(replacement, state.session);
      }
    });
  }

  Future<void> _showDifficulty() async {
    final choice = await showDifficultyDialog(
      context,
      anchorPoint: sudokuDialogAnchor(context),
    );
    if (mounted && choice != null) {
      await _choosePuzzle(choice, _controller.state);
    }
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, child) {
      final state = _controller.state;
      final play =
          state.showingGame && !state.storageError && !state.replacingPuzzle;
      final Widget screen;
      if (state.storageError || state.game == null || state.replacingPuzzle) {
        screen = StorageScreen(
          state: state,
          onRetry: _controller.retry,
          onReset: _showReset,
          onShowPrivacy: _showPrivacy,
        );
      } else if (play) {
        screen = SudokuScreen(
          state: state,
          controller: _controller,
          onChooseDifficulty: _showDifficulty,
          onShowPrivacy: _showPrivacy,
          onBack: () => _controller.showEntry(state.session),
        );
      } else {
        screen = EntryScreen(
          canContinue: state.canContinue,
          onContinue: () => _controller.continueGame(state.session),
          onChooseDifficulty: (difficulty) => _choosePuzzle(difficulty, state),
          onShowPrivacy: _showPrivacy,
        );
      }

      return PopScope<void>(
        canPop: !play,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && play) _controller.showEntry(state.session);
        },
        child: Scaffold(body: SudokuViewport(child: screen)),
      );
    },
  );
}

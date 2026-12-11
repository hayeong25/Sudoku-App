import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sudoku_offline/game/game_snapshot.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/game/sudoku_game.dart';
import 'package:sudoku_offline/main.dart';
import 'package:sudoku_offline/storage/game_store.dart';
import 'package:sudoku_offline/ui/sudoku_screen.dart';

const _solution =
    '451876932678293154923514786395741268216385479847962513162437895539128647784659321';
const _store = PlatformGameStore();

Finder _cell(int index) => find.byKey(ValueKey('cell-$index'));
Finder _digit(int value) => find.byKey(ValueKey('digit-$value'));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _waitForHome(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pumpAndSettle();
}

Future<void> _expectStored(WidgetTester tester, SudokuGame state) async {
  final expected = encodeGame(state);
  final timeout = Stopwatch()..start();
  String? actual;
  do {
    actual = await _store.readSnapshot();
    if (actual == expected) break;
    await tester.pump(const Duration(milliseconds: 20));
  } while (timeout.elapsed < const Duration(seconds: 5));
  expect(actual, expected);
  await tester.pumpAndSettle();
}

void main() {
  if (!const bool.fromEnvironment('SUDOKU_DISPOSABLE_TEST')) {
    throw StateError(
      'This test replaces local puzzle data. Use a disposable device and '
      '--dart-define=SUDOKU_DISPOSABLE_TEST=true.',
    );
  }

  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('plays, reloads the stored puzzle, undoes notes, and completes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final catalog = await SudokuCatalog.load();
      var game = catalog.newGame('puzzle-001');
      for (var cell = 3; cell < game.values.length; cell++) {
        if (game.givens[cell] == 0) {
          game = game.input(cell, int.parse(_solution[cell]), noteMode: false);
        } else {
          expect(game.givens[cell], int.parse(_solution[cell]));
        }
      }
      expect(game.values.take(3), [0, 0, 0]);
      await _store.writeProfile('{}');
      await _store.resetSnapshot(encodeGame(game));

      await tester.pumpWidget(const SudokuApp());
      await _waitForHome(tester);
      await _tap(tester, find.text('Continue'));

      await _tap(tester, _cell(0));
      await _tap(tester, _digit(4));
      game = game.input(0, 4, noteMode: false);
      await _expectStored(tester, game);

      await _tap(tester, _cell(1));
      await _tap(tester, find.byKey(const ValueKey('notes')));
      await _tap(tester, _digit(5));
      game = game.input(1, 5, noteMode: true);
      await _expectStored(tester, game);

      await _tap(tester, find.byTooltip('Back'));
      expect(find.text('Continue'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SudokuApp());
      await _waitForHome(tester);
      await _tap(tester, find.text('Continue'));
      expect(find.bySemanticsLabel('Row 1, column 1, 4'), findsOneWidget);
      expect(find.bySemanticsLabel('Row 1, column 2, notes 5'), findsOneWidget);
      await _expectStored(tester, game);

      await _tap(tester, find.byKey(const ValueKey('undo')));
      game = game.undo();
      await _expectStored(tester, game);
      expect(find.bySemanticsLabel('Row 1, column 2, blank'), findsOneWidget);

      await _tap(tester, _cell(1));
      await _tap(tester, _digit(5));
      game = game.input(1, 5, noteMode: false);
      await _expectStored(tester, game);

      await _tap(tester, _cell(2));
      await _tap(tester, _digit(1));
      game = game.input(2, 1, noteMode: false);
      await _expectStored(tester, game);
      expect(game.values.join(), _solution);
      expect(find.text('Puzzle Cleared'), findsOneWidget);
      await _tap(tester, find.text('View Result'));
      expect(find.text('Next Puzzle'), findsOneWidget);
      await _tap(tester, find.text('Home'));
      expect(find.text('Continue'), findsNothing);
      await _tap(tester, find.byTooltip('Stats'));
      expect(find.text('BEST TIME'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d{2}:\d{2}$')), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('moves a legacy Daily save to its own native slot', (
    tester,
  ) async {
    final catalog = await SudokuCatalog.load();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final initial = catalog.newGame('hard-001');
    final cell = initial.givens.indexOf(0);
    final daily = initial.input(cell, 4, noteMode: true);
    final snapshot = encodeGame(daily);
    await _store.resetSnapshot(snapshot);
    await _store.writeProfile(
      jsonEncode({
        'activePuzzle': daily.puzzleId,
        'activeSnapshot': gameSnapshotFingerprint(snapshot),
        'activeDay': day.toIso8601String(),
        'elapsed': 55,
        'hints': 1,
      }),
    );

    await tester.pumpWidget(const SudokuApp());
    await _waitForHome(tester);
    await _expectStored(tester, catalog.newGame());
    await _tap(tester, find.byKey(const ValueKey('new-game-play')));
    final board = find.byType(SudokuScreen);
    final classic = tester.widget<SudokuScreen>(board).state.game!;
    await _expectStored(tester, classic);
    await _tap(tester, find.byTooltip('Back'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const SudokuApp());
    await _waitForHome(tester);
    await _tap(tester, find.byKey(const ValueKey('daily-action')));
    final resumed = tester.widget<SudokuScreen>(board);
    expect(resumed.levelLabel, 'Daily');
    expect(resumed.hints, 1);
    expect(resumed.state.game, daily);
    await _expectStored(tester, classic);
  });
}

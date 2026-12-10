import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_offline/game/game_snapshot.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/main.dart';
import 'package:sudoku_offline/storage/game_store.dart';
import 'package:sudoku_offline/ui/sudoku_screen.dart';

final class MemoryGameStore implements GameStore {
  MemoryGameStore(this.snapshot);

  String? snapshot;
  bool unreadable = false;
  int resetCount = 0;

  @override
  Future<String?> readSnapshot() async {
    if (unreadable) throw const UnreadableSaveException();
    return snapshot;
  }

  @override
  Future<void> writeSnapshot(String value) async => snapshot = value;

  @override
  Future<void> resetSnapshot(String value) async {
    resetCount++;
    unreadable = false;
    snapshot = value;
  }
}

void main() {
  late SudokuCatalog catalog;

  setUp(() {
    catalog = SudokuCatalog.fromJson(
      File('assets/puzzles.json').readAsStringSync(),
    );
  });

  testWidgets('launches the Sudoku home screen with an offline difficulty', (
    tester,
  ) async {
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sudoku'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('cancelling the discard flow preserves a saved game', (
    tester,
  ) async {
    final game = catalog.newGame().input(0, 5, noteMode: false);
    final original = encodeGame(game);
    final store = MemoryGameStore(original);
    await tester.pumpWidget(SudokuApp(catalog: catalog, store: store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your current puzzle progress will be lost.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(store.snapshot, original);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Row 1, column 1, 5')), findsOneWidget);
  });

  testWidgets('grid lines contrast against cell states in both palettes', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final context = tester.element(find.byKey(const ValueKey('cell-0')));
      final colors = Theme.of(context).colorScheme;
      expect(colors.brightness, brightness);
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
      );
      expect(
        region.value.statusBarIconBrightness,
        brightness == Brightness.dark ? Brightness.light : Brightness.dark,
      );
      expect(region.value.statusBarBrightness, brightness);
      for (final background in [
        colors.surface,
        colors.primaryContainer,
        colors.surfaceContainerHighest,
        colors.errorContainer,
      ]) {
        final line = colors.outline.computeLuminance();
        final fill = background.computeLuminance();
        final lighter = line > fill ? line : fill;
        final darker = line > fill ? fill : line;
        expect((lighter + 0.05) / (darker + 0.05), greaterThanOrEqualTo(3));
      }
    }
  });

  testWidgets(
    'candidate glyphs grow within the same square at large text sizes',
    (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final game = catalog.newGame().input(0, 2, noteMode: true);
      await tester.pumpWidget(
        SudokuApp(catalog: catalog, store: MemoryGameStore(encodeGame(game))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      final candidate = find.descendant(
        of: find.byKey(const ValueKey('cell-0')),
        matching: find.text('2'),
      );
      final standard = tester.widget<Text>(candidate).style!.fontSize!;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      final enlarged = tester.widget<Text>(candidate).style!.fontSize!;
      expect(enlarged, greaterThan(standard));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a new puzzle can select the same board position', (
    tester,
  ) async {
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    final board = find.byType(SudokuScreen);
    final model = tester.widget<SudokuScreen>(board).controller;
    final cell = find.byKey(const ValueKey('cell-0'));
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(model.state.selectedCell, 0);

    await tester.tap(find.text('Difficulty'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    expect(model.state.selectedCell, isNull);
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(model.state.selectedCell, 0);
  });

  testWidgets('late edits require a new discard confirmation', (tester) async {
    final game = catalog.newGame().input(0, 5, noteMode: false);
    final store = MemoryGameStore(encodeGame(game));
    await tester.pumpWidget(SudokuApp(catalog: catalog, store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<SudokuScreen>(find.byType(SudokuScreen))
        .controller;

    await tester.tap(find.text('Difficulty'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your current puzzle progress will be lost.'),
      findsOneWidget,
    );

    await controller.select(1, controller.state.session);
    await controller.digit(7, controller.state.session);
    final latest = store.snapshot;
    await tester.tap(find.text('Start new puzzle'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your progress changed.'), findsOneWidget);
    expect(store.snapshot, latest);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.snapshot, latest);
    expect(controller.state.game!.values[1], 7);
  });

  testWidgets('corrupt data is reset only after confirming the reset dialog', (
    tester,
  ) async {
    final store = MemoryGameStore('damaged')..unreadable = true;
    await tester.pumpWidget(SudokuApp(catalog: catalog, store: store));
    await tester.pumpAndSettle();
    expect(find.text('Discard saved progress?'), findsOneWidget);
    await tester.tap(find.text('Discard saved progress?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.snapshot, 'damaged');
    expect(store.resetCount, 0);

    await tester.tap(find.text('Discard saved progress?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start new puzzle'));
    await tester.pumpAndSettle();
    expect(store.resetCount, 1);
    expect(find.text('Easy'), findsOneWidget);
  });
}

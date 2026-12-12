import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_offline/game/game_snapshot.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/main.dart';
import 'package:sudoku_offline/storage/game_store.dart';
import 'package:sudoku_offline/ui/sudoku_screen.dart';

final class MemoryGameStore implements GameStore, GameProfileStore {
  MemoryGameStore(this.snapshot, {this.beforeRead});

  String? snapshot;
  String? profile;
  final Future<void>? beforeRead;
  bool unreadable = false;
  int resetCount = 0;

  @override
  Future<String?> readSnapshot() async {
    await beforeRead;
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

  @override
  Future<String?> readProfile() async => profile;

  @override
  Future<void> writeProfile(String value) async => profile = value;
}

Future<void> _waitForHome(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

Future<void> _playEasy(WidgetTester tester) async {
  await tester.tap(find.text('Easy'));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('new-game-play')));
  await tester.pumpAndSettle();
}

void main() {
  late SudokuCatalog catalog;

  setUp(() {
    catalog = SudokuCatalog.fromJson(
      File('assets/puzzles.json').readAsStringSync(),
    );
  });

  testWidgets('shows entry for 2 seconds before opening home', (tester) async {
    final rasterized = Completer<void>();
    await tester.pumpWidget(
      SudokuApp(
        catalog: catalog,
        store: MemoryGameStore(null),
        firstFrameRasterized: rasterized.future,
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Calm logic, anywhere.'), findsOneWidget);
    rasterized.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Calm logic, anywhere.'));
    await tester.pump(const Duration(milliseconds: 999));
    expect(find.text('Calm logic, anywhere.'), findsOneWidget);
    expect(find.text('Easy'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Cellbirch Sudoku'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('keeps entry visible during a slow initial save read', (
    tester,
  ) async {
    final ready = Completer<void>();
    await tester.pumpWidget(
      SudokuApp(
        catalog: catalog,
        store: MemoryGameStore(null, beforeRead: ready.future),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Calm logic, anywhere.'), findsOneWidget);
    expect(find.text('Loading your puzzle…'), findsNothing);

    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('NEW GAME'), findsOneWidget);
  });

  testWidgets('settings fits the emulator and scrolls on shorter screens', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final font = FontLoader('Noto Sans KR');
      for (final weight in [400, 600, 700]) {
        font.addFont(rootBundle.load('assets/fonts/NotoSansKR-$weight.ttf'));
      }
      await font.load();
    });
    await tester.binding.setSurfaceSize(const Size(411, 659));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await _waitForHome(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final scroll = find.byType(Scrollable);
    final position = tester.state<ScrollableState>(scroll).position;
    expect(position.maxScrollExtent, 0);
    expect(find.text('Privacy Policy').hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Sound')).dy,
      lessThan(tester.getTopLeft(find.text('Haptics')).dy),
    );
    expect(find.text('Reset Stats').hitTestable(), findsOneWidget);
    final gameplay = find.text('GAMEPLAY');
    Rect panelBounds(Finder label) => tester.getRect(
      find.ancestor(
        of: label,
        matching: find.byWidgetPredicate(
          (widget) => widget is Material && widget.shape is Border,
        ),
      ),
    );
    final gameplayPanel = panelBounds(gameplay);
    final soundPanel = panelBounds(find.text('SOUND & HAPTICS'));
    final privacyPanel = panelBounds(find.text('Privacy Policy'));
    expect(soundPanel.top - gameplayPanel.bottom, 12);
    expect(privacyPanel.top - soundPanel.bottom, 12);
    expect(find.text('How to Play'), findsNothing);

    final autoCheck = find.text('Auto-Check');
    final sound = find.text('Sound');
    EdgeInsetsGeometry rowPadding(Finder label) {
      final row = find.ancestor(of: label, matching: find.byType(InkWell));
      final padding = tester.widget<InkWell>(row).child! as Padding;
      return padding.padding;
    }

    expect(rowPadding(autoCheck), rowPadding(sound));
    expect(rowPadding(autoCheck), rowPadding(find.text('Privacy Policy')));
    for (final label in [
      'Auto-Check',
      'Sound',
      'Haptics',
      'Privacy Policy',
      'Reset Stats',
    ]) {
      expect(tester.widget<Text>(find.text(label)).style?.fontSize, 13);
    }
    expect(
      tester
          .widget<Text>(find.text('Highlight incorrect numbers'))
          .style
          ?.fontSize,
      12,
    );
    final vibrationHeader = find.byWidgetPredicate(
      (widget) =>
          widget is Icon &&
          widget.icon == Icons.vibration_outlined &&
          widget.size == 16,
    );
    expect(tester.widget<Icon>(vibrationHeader).color, const Color(0xFF6FD0A8));
    expect(find.text('Same as the selected digit'), findsOneWidget);

    final beforeDrag = tester.getRect(gameplay);
    await tester.drag(scroll, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(tester.getRect(gameplay), beforeDrag);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.text('Reset Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Stats').hitTestable(), findsOneWidget);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    position.jumpTo(0);

    await tester.binding.setSurfaceSize(const Size(390, 480));
    await tester.pumpAndSettle();
    expect(position.maxScrollExtent, greaterThan(0));
    await tester.drag(scroll, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(position.pixels, position.maxScrollExtent);
    expect(find.text('Reset Stats').hitTestable(), findsOneWidget);
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
  });

  testWidgets('opens privacy policy directly from settings', (tester) async {
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await _waitForHome(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final privacy = find.text('Privacy Policy');
    expect(privacy, findsOneWidget);
    await tester.ensureVisible(privacy);
    await tester.tap(privacy);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    final policy = tester.widget<Text>(
      find.textContaining('This app works offline'),
    );
    expect(policy.data!.split('\n\n'), hasLength(3));
  });

  testWidgets('cancelling the discard flow preserves a saved game', (
    tester,
  ) async {
    final game = catalog.newGame().input(0, 5, noteMode: false);
    final original = encodeGame(game);
    final store = MemoryGameStore(original);
    await tester.pumpWidget(SudokuApp(catalog: catalog, store: store));
    await _waitForHome(tester);

    await _playEasy(tester);
    expect(find.text('Start a new game?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(store.snapshot, original);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Row 1, column 1, 5')), findsOneWidget);
  });

  testWidgets('uses the Stitch palette under both system brightness values', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      SudokuApp(catalog: catalog, store: MemoryGameStore(null)),
    );
    await _waitForHome(tester);
    await _playEasy(tester);

    for (final brightness in Brightness.values) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final context = tester.element(find.byKey(const ValueKey('cell-0')));
      final colors = Theme.of(context).colorScheme;
      expect(colors.brightness, Brightness.dark);
      expect(colors.surface, const Color(0xFF181B20));
      expect(colors.primary, const Color(0xFF6FD0A8));
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
      );
      expect(region.value.statusBarIconBrightness, Brightness.light);
      expect(region.value.statusBarBrightness, Brightness.dark);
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
      await _waitForHome(tester);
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
    await _waitForHome(tester);
    await _playEasy(tester);
    final board = find.byType(SudokuScreen);
    final model = tester.widget<SudokuScreen>(board).controller;
    final cell = find.byKey(const ValueKey('cell-0'));
    await tester.tap(cell);
    await tester.pumpAndSettle();
    expect(model.state.selectedCell, 0);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _playEasy(tester);
    await tester.tap(find.text('Start New'));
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
    await _waitForHome(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<SudokuScreen>(find.byType(SudokuScreen))
        .controller;

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await _playEasy(tester);
    expect(find.text('Start a new game?'), findsOneWidget);

    await controller.select(1, controller.state.session);
    await controller.digit(7, controller.state.session);
    final latest = store.snapshot;
    await tester.tap(find.text('Start New'));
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
    await _waitForHome(tester);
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

  testWidgets('settings apply to play and survive an app relaunch', (
    tester,
  ) async {
    final store = MemoryGameStore(null);
    final app = SudokuApp(catalog: catalog, store: store);
    await tester.pumpWidget(app);
    await _waitForHome(tester);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Timer'));
    await tester.tap(find.text('Timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back to Home'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await _waitForHome(tester);
    await _playEasy(tester);
    expect(find.text('00:00'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsNothing);
  });
}

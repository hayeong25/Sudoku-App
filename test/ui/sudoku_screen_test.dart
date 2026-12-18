import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_offline/game/game_controller.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/storage/game_store.dart';
import 'package:sudoku_offline/ui/sudoku_screen.dart';

class _MemoryStore implements GameStore {
  @override
  Future<String?> readSnapshot() async => null;

  @override
  Future<void> writeSnapshot(String snapshot) async {}

  @override
  Future<void> resetSnapshot(String snapshot) async {}
}

Future<GameController> _mount(
  WidgetTester tester, {
  TextScaler? scale,
  String elapsed = '00:00',
  int mistakes = 0,
  bool paused = false,
  VoidCallback? onPause,
  VoidCallback? onResume,
  VoidCallback? onRetry,
}) async {
  final catalog = await tester.runAsync(SudokuCatalog.load);
  final controller = GameController(catalog: catalog!, store: _MemoryStore());
  await controller.ready;
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scale),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, child) => SudokuScreen(
                state: controller.state,
                controller: controller,
                onBack: () {},
                elapsed: elapsed,
                mistakes: mistakes,
                paused: paused,
                onPause: onPause,
                onResume: onResume,
                onRetry: onRetry,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return controller;
}

Finder _cell(int index) => find.byKey(ValueKey('cell-$index'));

void main() {
  testWidgets('portrait places the tools and all digits below the board', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(411, 658));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _mount(tester);

    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('0/3'), findsOneWidget);
    final undo = tester.getRect(find.byKey(const ValueKey('undo')));
    final first = tester.getRect(find.byKey(const ValueKey('digit-1')));
    final last = tester.getRect(find.byKey(const ValueKey('digit-9')));
    expect(undo.top, greaterThan(tester.getRect(_cell(80)).bottom));
    expect(first.top, greaterThan(undo.bottom));
    expect(last.top, greaterThan(first.bottom));
    await tester.ensureVisible(find.byKey(const ValueKey('digit-9')));
    expect(find.byKey(const ValueKey('digit-9')).hitTestable(), findsOneWidget);
  });

  for (final size in const [
    Size(280, 420),
    Size(320, 568),
    Size(411, 658),
    Size(560, 300),
    Size(840, 640),
    Size(800, 1100),
  ]) {
    testWidgets('Android controls fit at $size with large text', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _mount(
        tester,
        scale: const TextScaler.linear(2),
        onPause: () {},
        onResume: () {},
      );
      final notes = find.byKey(const ValueKey('notes'));
      final label = find.descendant(
        of: notes,
        matching: find.text('Notes OFF'),
      );
      expect(tester.widget<Text>(label).textScaler, isNull);
      expect(tester.getSize(find.text('Erase')).height, closeTo(36, 1));
      for (final control in [
        find.byTooltip('Back'),
        find.byTooltip('Pause'),
        notes,
        for (var digit = 1; digit <= 9; digit++)
          find.byKey(ValueKey('digit-$digit')),
      ]) {
        await tester.ensureVisible(control);
        await tester.pump();
        final bounds = tester.getSize(control);
        expect(bounds.width, greaterThanOrEqualTo(kMinInteractiveDimension));
        expect(bounds.height, greaterThanOrEqualTo(kMinInteractiveDimension));
        expect(control.hitTestable(), findsOneWidget);
      }
      final semantics = tester.ensureSemantics();
      try {
        await tester.pump();
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final failed in [false, true]) {
    testWidgets(
      'compact large-text overlay keeps its action usable ($failed)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(640, 220));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var presses = 0;
        await _mount(
          tester,
          scale: const TextScaler.linear(2),
          paused: !failed,
          mistakes: failed ? 3 : 0,
          onResume: () => presses++,
          onRetry: () => presses++,
        );
        final action = find.text(failed ? 'Retry' : 'Resume');
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(action);
        await tester.pump();
        await tester.tap(action.hitTestable());
        expect(presses, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (width, scale) in [(150.0, 2.0), (150.0, 3.5), (120.0, 3.5)]) {
    testWidgets('play header fits at ${width}dp with ${scale}x text', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var pauses = 0;
      await _mount(
        tester,
        scale: TextScaler.linear(scale),
        elapsed: '150:00',
        onPause: () => pauses++,
      );

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Back').hitTestable(), findsOneWidget);
      expect(find.text('150:00').hitTestable(), findsOneWidget);
      final pause = find.byTooltip('Pause').hitTestable();
      expect(pause, findsOneWidget);
      expect(
        tester.getSize(pause),
        const Size.square(kMinInteractiveDimension),
      );
      await tester.tap(pause);
      expect(pauses, 1);
    });
  }

  testWidgets('landscape keeps all nine rows on screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(680, 380));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _mount(tester);

    expect(tester.getRect(_cell(80)).bottom, lessThanOrEqualTo(380));
    expect(tester.getRect(_cell(0)).top, greaterThanOrEqualTo(0));
  });

  testWidgets('all 81 cells have distinct hit bounds and semantic labels', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    final controller = await _mount(tester);

    expect(
      find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> && key.value.startsWith('cell-');
      }),
      findsNWidgets(81),
    );
    expect(find.bySemanticsLabel('Row 1, column 1, blank'), findsOneWidget);
    final hitRegions = <Rect>{};
    for (var index = 0; index < 81; index++) {
      final cell = _cell(index);
      final label = tester.getSemantics(cell).label;
      expect(
        label,
        startsWith('Row ${index ~/ 9 + 1}, column ${index % 9 + 1}, '),
      );
      final region = tester.getRect(cell);
      expect(
        hitRegions.every(
          (other) => !other.deflate(0.01).overlaps(region.deflate(0.01)),
        ),
        isTrue,
      );
      hitRegions.add(region);
    }

    final first = tester.getRect(_cell(0));
    final second = tester.getRect(_cell(1));
    expect(first.right, closeTo(second.left, 0.01));
    await tester.tapAt(Offset(first.right - 0.5, first.center.dy));
    await tester.pump();
    expect(controller.state.selectedCell, 0);
    await tester.tapAt(Offset(second.left + 0.5, second.center.dy));
    await tester.pump();
    expect(controller.state.selectedCell, 1);
    semantics.dispose();
  });

  testWidgets('keyboard moves the selected cell and edits the focused square', (
    tester,
  ) async {
    final controller = await _mount(tester);

    await tester.tap(_cell(0));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.state.selectedCell, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad4);
    await tester.pump();
    expect(controller.state.game!.values[1], 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(controller.state.game!.values[1], 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(controller.state.selectedCell, 2);
  });

  testWidgets(
    'duplicate cells have a visible underline and a spoken conflict',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await _mount(tester);
        await tester.tap(_cell(0));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.digit8);
        await tester.pump();

        expect(
          find.bySemanticsLabel('Row 1, column 1, 8, conflicting number'),
          findsOneWidget,
        );
        expect(find.text('Underlined numbers are duplicates'), findsOneWidget);
        expect(find.byKey(const ValueKey('conflict-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('conflict-3')), findsOneWidget);
      } finally {
        handle.dispose();
      }
    },
  );
  testWidgets('keyboard focus survives the responsive layout change', (
    tester,
  ) async {
    final controller = await _mount(tester);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.tap(_cell(0));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(controller.state.selectedCell, 1);

    await tester.binding.setSurfaceSize(const Size(350, 640));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    await tester.pump();

    expect(controller.state.selectedCell, 1);
    expect(controller.state.game!.values[1], 5);
  });
  testWidgets('narrow large text keeps the board and keypad accessible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(280, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = await _mount(tester, scale: const TextScaler.linear(2));

    await tester.ensureVisible(_cell(0));
    await tester.tap(_cell(0));
    await tester.pump();
    final notes = find.byKey(const ValueKey('notes'));
    await tester.ensureVisible(notes);
    await tester.tap(notes);
    await tester.pump();
    final digit = find.byKey(const ValueKey('digit-2'));
    await tester.ensureVisible(digit);
    await tester.tap(digit);
    await tester.pump();

    expect(controller.state.game!.notes[0], 1 << 2);
    expect(
      find.descendant(of: _cell(0), matching: find.text('2')),
      findsOneWidget,
    );
    expect(tester.getSemantics(_cell(0)).label, 'Row 1, column 1, notes 2');
    semantics.dispose();
    expect(find.text('notes 2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large row and column controls select a cell and cancel safely', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.binding.setSurfaceSize(const Size(280, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = await _mount(
        tester,
        scale: const TextScaler.linear(2),
      );
      Future<void> choose(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(kMinInteractiveDimension));
        expect(size.height, greaterThanOrEqualTo(kMinInteractiveDimension));
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final opener = find.widgetWithText(OutlinedButton, 'Choose cell');
      await choose(opener);
      await choose(find.widgetWithText(TextButton, 'Row 9'));
      await choose(find.widgetWithText(TextButton, 'Change row'));
      await choose(find.widgetWithText(TextButton, 'Row 1'));
      await choose(find.widgetWithText(TextButton, 'Cancel'));
      expect(controller.state.selectedCell, isNull);

      await choose(opener);
      await choose(find.widgetWithText(TextButton, 'Row 1'));
      final cell = find.widgetWithText(TextButton, 'Column 1 · blank');
      expect(tester.getSemantics(cell).label, 'Row 1, column 1, blank');
      await choose(cell);
      expect(controller.state.selectedCell, 0);

      await choose(find.byKey(const ValueKey('digit-2')));
      expect(controller.state.game!.values[0], 2);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_offline/game/game_controller.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/ui/entry_screen.dart';
import 'package:sudoku_offline/ui/sudoku_dialogs.dart';

void main() {
  testWidgets(
    'entry chooses the Normal tier and offers progress conditionally',
    (tester) async {
      SudokuDifficulty? chosen;
      var continued = 0;
      var privacy = 0;
      Widget app(bool canContinue) => MaterialApp(
        home: Scaffold(
          body: EntryScreen(
            canContinue: canContinue,
            onContinue: () => continued++,
            onChooseDifficulty: (value) => chosen = value,
            onShowPrivacy: () => privacy++,
          ),
        ),
      );

      await tester.pumpWidget(app(false));
      expect(find.text('Sudoku'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      await tester.tap(find.text('Normal'));
      expect(chosen, SudokuDifficulty.medium);
      await tester.tap(find.text('Privacy policy'));
      expect(privacy, 1);

      await tester.pumpWidget(app(true));
      await tester.tap(find.text('Continue'));
      expect(continued, 1);
    },
  );

  testWidgets('entry controls remain reachable with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 345);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SudokuDifficulty? chosen;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: EntryScreen(
            canContinue: true,
            onContinue: () {},
            onChooseDifficulty: (value) => chosen = value,
            onShowPrivacy: () {},
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Hard'));
    await tester.tap(find.text('Hard'));
    expect(chosen, SudokuDifficulty.hard);
    expect(tester.takeException(), isNull);
  });

  testWidgets('storage only offers destructive reset for unreadable data', (
    tester,
  ) async {
    var retried = 0;
    var reset = 0;
    Widget app(SudokuState state) => MaterialApp(
      home: Scaffold(
        body: StorageScreen(
          state: state,
          onRetry: () => retried++,
          onReset: () => reset++,
          onShowPrivacy: () {},
        ),
      ),
    );

    await tester.pumpWidget(app(const SudokuState()));
    expect(find.text('Loading your puzzle…'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Discard saved progress?'), findsNothing);

    await tester.pumpWidget(app(const SudokuState(storageError: true)));
    expect(find.text('Your game could not be read or saved.'), findsOneWidget);
    expect(find.text('Discard saved progress?'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    await tester.pumpWidget(
      app(const SudokuState(storageError: true, unreadableSave: true)),
    );
    expect(find.text('Saved progress could not be opened.'), findsOneWidget);
    await tester.tap(find.text('Discard saved progress?'));
    expect(reset, 1);
  });

  testWidgets('difficulty dialog applies a tier and cancel returns null', (
    tester,
  ) async {
    SudokuDifficulty? chosen = SudokuDifficulty.hard;
    await tester.pumpWidget(
      _dialogApp((context) async {
        chosen = await showDifficultyDialog(context, anchorPoint: Offset.zero);
      }),
    );
    await _openDialog(tester);
    await tester.tap(find.text('Normal'));
    await tester.pumpAndSettle();
    expect(chosen, SudokuDifficulty.medium);

    await _openDialog(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(chosen, isNull);
  });

  testWidgets('updated discard confirmation demands another explicit choice', (
    tester,
  ) async {
    bool? accepted;
    await tester.pumpWidget(
      _dialogApp((context) async {
        accepted = await showDiscardDialog(context, updated: true);
      }),
    );
    await _openDialog(tester);
    expect(
      find.text(
        'Your progress changed. Starting a new puzzle will discard your latest progress.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(accepted, isNot(true));

    await _openDialog(tester);
    await tester.tap(find.text('Start new puzzle'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
  });

  testWidgets('reset confirmation is explicit and privacy exposes licenses', (
    tester,
  ) async {
    bool? accepted;
    await tester.pumpWidget(
      _dialogApp((context) async {
        accepted = await showResetDialog(context);
      }),
    );
    await _openDialog(tester);
    expect(find.text('Discard saved progress?'), findsOneWidget);
    await tester.tap(find.text('Start new puzzle'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);

    await tester.pumpWidget(_dialogApp(showPrivacyDialog));
    await _openDialog(tester);
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.textContaining('works offline'), findsOneWidget);
    await tester.tap(find.text('Open source licenses'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
  testWidgets('iOS privacy uses iOS storage and purchase wording', (
    tester,
  ) async {
    await tester.pumpWidget(
      _dialogApp(showPrivacyDialog, platform: TargetPlatform.iOS),
    );
    await _openDialog(tester);
    expect(find.textContaining('uninstalling the app'), findsOneWidget);
    expect(
      find.textContaining('The App Store handles purchases'),
      findsOneWidget,
    );
    expect(find.textContaining('Google Play'), findsNothing);
  });

  testWidgets('privacy and licenses stay in the anchored fold pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    tester.view.displayFeatures = const [
      ui.DisplayFeature(
        bounds: Rect.fromLTRB(360, 0, 390, 600),
        type: ui.DisplayFeatureType.hinge,
        state: ui.DisplayFeatureState.postureFlat,
      ),
    ];
    addTearDown(tester.view.resetDisplayFeatures);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _dialogApp(
        (context) =>
            showPrivacyDialog(context, anchorPoint: const Offset(500, 300)),
      ),
    );
    await _openDialog(tester);
    expect(
      tester.getRect(find.byType(AlertDialog)).left,
      greaterThanOrEqualTo(390),
    );
    await tester.tap(find.text('Open source licenses'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(LicensePage)).left,
      greaterThanOrEqualTo(390),
    );
  });
}

Widget _dialogApp(
  Future<void> Function(BuildContext) open, {
  TargetPlatform? platform,
}) => MaterialApp(
  theme: ThemeData(platform: platform),
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () => open(context),
        child: const Text('Open dialog'),
      ),
    ),
  ),
);

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.text('Open dialog'));
  await tester.pumpAndSettle();
}

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_offline/game/game_controller.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/ui/stitch_home.dart';
import 'package:sudoku_offline/ui/stitch_secondary.dart';
import 'package:sudoku_offline/ui/storage_screen.dart';
import 'package:sudoku_offline/ui/sudoku_dialogs.dart';
import 'package:sudoku_offline/ui/sudoku_viewport.dart';

void main() {
  testWidgets(
    'home chooses the Normal tier and offers progress conditionally',
    (tester) async {
      SudokuDifficulty? chosen;
      var continued = 0;
      Widget app(bool canContinue) => MaterialApp(
        home: Scaffold(
          body: _home(
            canContinue: canContinue,
            onContinue: () => continued++,
            onPlay: (value) => chosen = value,
          ),
        ),
      );

      await tester.pumpWidget(app(false));
      final title = find.text('Cellbirch Sudoku');
      expect(tester.widget<Text>(title).style?.fontSize, 18);
      final logo = tester.widget<Image>(find.byType(Image));
      expect((logo.image as AssetImage).assetName, 'assets/cellbirch_icon.png');
      for (final label in ['Stats', 'Settings']) {
        expect(
          tester.getSize(find.byTooltip(label)),
          const Size.square(kMinInteractiveDimension),
        );
      }
      expect(find.text('Continue'), findsNothing);
      await tester.tap(find.text('Normal'));
      await tester.tap(find.byKey(const ValueKey('new-game-play')));
      expect(chosen, SudokuDifficulty.medium);

      await tester.pumpWidget(app(true));
      await tester.tap(find.text('Continue'));
      expect(continued, 1);
    },
  );

  testWidgets(
    'home fits four, five, and six calendar weeks without scrolling',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(411, 659));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: _home(
              canContinue: true,
              onContinue: () {},
              onPlay: (_) {},
              currentDaily: DateTime(2021, 2, 28),
            ),
          ),
        ),
      );

      final dailyAction = find.byKey(const ValueKey('daily-action'));
      final newGame = find.text('NEW GAME');
      final newGameCard = find.byKey(const ValueKey('new-game-card'));
      final nextMonth = find.byTooltip('Next month');
      expect(find.byType(Scrollable), findsNothing);
      expect(dailyAction.hitTestable(), findsOneWidget);
      for (final month in ['2021.03', '2021.04', '2021.05']) {
        await tester.tap(nextMonth);
        await tester.pumpAndSettle();
        expect(find.text(month), findsOneWidget);
        expect(dailyAction.hitTestable(), findsOneWidget);
      }
      expect(find.text('31').hitTestable(), findsOneWidget);
      expect(find.text('Go to unfinished daily puzzle'), findsNothing);
      final compactTop = tester.getTopLeft(newGame).dy;
      final compactHeight = tester.getRect(newGameCard).height;

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(newGame).dy, greaterThan(compactTop));
      expect(tester.getRect(newGameCard).height, greaterThan(compactHeight));
      expect(dailyAction.hitTestable(), findsOneWidget);
    },
  );

  testWidgets('new game keeps its height without classic progress', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [const Size(411, 659), const Size(322, 560)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          home: Scaffold(
            body: _home(
              canContinue: false,
              onContinue: () {},
              onPlay: (_) {},
              currentDaily: DateTime(2021, 4, 30),
            ),
          ),
        ),
      );
      final newGame = find.byKey(const ValueKey('new-game-card'));
      final aprilHeight = tester.getRect(newGame).height;
      expect(find.text('2021.04'), findsOneWidget);

      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('2021.05'), findsOneWidget);
      expect(tester.getRect(newGame).height, closeTo(aprilHeight, 0.01));

      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      if (size.width == 411) {
        expect(scroll.position.maxScrollExtent, 0);
      } else {
        expect(scroll.position.maxScrollExtent, greaterThan(0));
      }
      final dailyAction = find.byKey(const ValueKey('daily-action'));
      await tester.ensureVisible(dailyAction);
      await tester.pumpAndSettle();
      expect(dailyAction.hitTestable(), findsOneWidget);
    }
  });

  testWidgets(
    'daily action refreshes its selection after the date rolls back',
    (tester) async {
      var now = DateTime(2026, 4, 1, 12);
      final openedDays = <DateTime>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: _home(
              canContinue: false,
              onContinue: () {},
              onPlay: (_) {},
              onDaily: openedDays.add,
              now: () => now,
            ),
          ),
        ),
      );

      final dailyAction = find.byKey(const ValueKey('daily-action'));
      expect(find.text('2026.04'), findsOneWidget);
      now = DateTime(2026, 3, 31, 12);

      await tester.tap(dailyAction);
      await tester.pumpAndSettle();
      expect(openedDays, isEmpty);
      expect(find.text('2026.03'), findsOneWidget);

      await tester.tap(dailyAction);
      expect(openedDays, [DateTime(2026, 3, 31)]);
    },
  );

  testWidgets('daily dates expose progress to assistive technology', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final solved = DateTime(today.year, today.month, 0);
    final inProgress = DateTime(solved.year, solved.month, solved.day - 1);
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: _home(
              canContinue: false,
              onContinue: () {},
              onPlay: (_) {},
              currentDaily: inProgress,
              completedDays: {solved: '04:52'},
            ),
          ),
        ),
      );

      final localizations = MaterialLocalizations.of(
        tester.element(find.text('DAILY')),
      );
      String stateOf(DateTime day) => tester
          .getSemantics(
            find.bySemanticsLabel(localizations.formatFullDate(day)),
          )
          .value;

      expect(stateOf(inProgress), 'In progress');
      expect(stateOf(solved), 'Solved, 04:52');
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(stateOf(today), 'Today');
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('large daily picker selects past dates and reports progress', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(411, 659));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final today = DateTime(2026, 5, 12);
    var now = today;
    final ongoing = DateTime(2026, 5, 10);
    final solved = DateTime(2026, 4, 30);
    DateTime? played;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _home(
            canContinue: true,
            onContinue: () {},
            onPlay: (_) {},
            now: () => now,
            currentDaily: ongoing,
            completedDays: {solved: '04:52'},
            onDaily: (date) => played = date,
          ),
        ),
      ),
    );
    final opener = find.byTooltip('Choose daily date');
    expect(tester.getSize(opener), const Size.square(kMinInteractiveDimension));
    final dialog = find.byType(Dialog);
    Finder inside(Finder finder) =>
        find.descendant(of: dialog, matching: finder);
    String dateLabel(DateTime day) =>
        MaterialLocalizations.of(tester.element(dialog)).formatFullDate(day);

    await tester.tap(opener);
    await tester.pumpAndSettle();
    expect(find.text('Play a daily puzzle'), findsOneWidget);
    expect(inside(find.text('In progress')), findsOneWidget);
    expect(
      inside(find.text(dateLabel(today.add(const Duration(days: 1))))),
      findsNothing,
    );
    final next = inside(find.byTooltip('Next month'));
    final previous = inside(find.byTooltip('Previous month'));
    final cancel = inside(find.widgetWithText(TextButton, 'Cancel'));
    expect(tester.getSize(next), const Size.square(kMinInteractiveDimension));
    expect(
      tester.getSize(previous),
      const Size.square(kMinInteractiveDimension),
    );
    expect(
      tester.getSize(cancel).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(of: next, matching: find.byType(IconButton)),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(played, isNull);

    await tester.tap(opener);
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.text('April 2026'), findsOneWidget);
    final date = find.widgetWithText(TextButton, dateLabel(solved));
    expect(
      tester.getSize(date).width,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
    expect(
      tester.getSize(date).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
    expect(inside(find.text('Solved, 04:52')), findsOneWidget);
    await tester.tap(date);
    await tester.pumpAndSettle();
    expect(played, solved);
    expect(dialog, findsNothing);

    played = null;
    await tester.tap(opener);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    final oldToday = find.widgetWithText(TextButton, dateLabel(today));
    now = DateTime(2026, 5, 11);
    await tester.tap(oldToday);
    await tester.pumpAndSettle();
    expect(played, isNull);
    expect(find.text('MAY 11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('daily picker can start the selected date after folding', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetDisplayFeatures);
    final today = DateTime(2026, 5, 12);
    DateTime? played;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SudokuViewport(
            child: _home(
              canContinue: false,
              onContinue: () {},
              onPlay: (_) {},
              now: () => today,
              onDaily: (date) => played = date,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Choose daily date'));
    await tester.pumpAndSettle();

    tester.view.displayFeatures = const [
      ui.DisplayFeature(
        bounds: Rect.fromLTRB(390, 0, 410, 600),
        type: ui.DisplayFeatureType.hinge,
        state: ui.DisplayFeatureState.postureHalfOpened,
      ),
    ];
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    final dateLabel = MaterialLocalizations.of(tester.element(dialog))
        .formatFullDate(today);
    await tester.tap(find.widgetWithText(TextButton, dateLabel));
    await tester.pumpAndSettle();
    expect(played, today);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short home preserves large text and usable game targets', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 345);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SudokuDifficulty? chosen;
    DateTime? openedDaily;
    final savedDaily = DateTime(2021, 2, 28);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: _home(
            canContinue: true,
            onContinue: () {},
            onPlay: (value) => chosen = value,
            onDaily: (day) => openedDaily = day,
            currentDaily: savedDaily,
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Hard'));
    await tester.tap(find.text('Hard'));
    final play = find.byKey(const ValueKey('new-game-play'));
    await tester.ensureVisible(play);
    expect(tester.getRect(play).height, greaterThanOrEqualTo(48));
    await tester.tap(play);
    expect(chosen, SudokuDifficulty.hard);

    final previous = find.byTooltip('Previous month');
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    expect(tester.getRect(previous).size, const Size(48, 48));
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.text('2021.01'), findsOneWidget);

    final day = find.ancestor(
      of: find.text('15'),
      matching: find.byType(InkWell),
    );
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    expect(tester.getRect(day).size, const Size(48, 48));
    await tester.tap(day);
    await tester.pumpAndSettle();

    final daily = find.byKey(const ValueKey('daily-action'));
    await tester.ensureVisible(daily);
    await tester.pumpAndSettle();
    expect(tester.getRect(daily).height, greaterThanOrEqualTo(48));
    expect(daily.hitTestable(), findsOneWidget);
    await tester.tap(daily);
    expect(openedDaily, DateTime(2021, 1, 15));
    expect(find.byType(Scrollable), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home navigation fits a very narrow pane with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(150, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(3.5)),
          child: child!,
        ),
        home: Scaffold(
          body: _home(canContinue: true, onContinue: () {}, onPlay: (_) {}),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Stats').hitTestable(), findsOneWidget);
    expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
    expect(find.byType(Scrollable), findsOneWidget);
    final dateChooser = find.byTooltip('Choose daily date');
    expect(
      tester.getSize(dateChooser),
      const Size.square(kMinInteractiveDimension),
    );
    await tester.tap(dateChooser);
    await tester.pumpAndSettle();
    final cancel = find.widgetWithText(TextButton, 'Cancel');
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(cancel).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final daily = find.byKey(const ValueKey('daily-action'));
    await tester.ensureVisible(daily);
    await tester.pumpAndSettle();
    expect(tester.getRect(daily).width, greaterThanOrEqualTo(48));
    expect(tester.getRect(daily).height, greaterThanOrEqualTo(48));
    expect(daily.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('entry and settings fit a very narrow pane with large text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(150, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget app(Widget screen) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(3.5)),
        child: child!,
      ),
      home: Scaffold(body: screen),
    );

    await tester.pumpWidget(app(const StitchEntryScreen(version: 'v0.2.0')));
    expect(tester.takeException(), isNull);
    expect(find.text('Cellbirch Sudoku'), findsOneWidget);

    var changes = 0;
    await tester.pumpWidget(
      app(
        StitchSettingsScreen(
          version: 'v0.2.0',
          enabled: const {},
          onToggle: (_) => changes++,
          onResetStats: () {},
          onPrivacy: () {},
          onBack: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final sound = find.text('Sound');
    await tester.ensureVisible(sound);
    await tester.pumpAndSettle();
    await tester.tap(sound);
    expect(changes, 1);
    expect(find.byTooltip('Back to Home').hitTestable(), findsOneWidget);
  });

  testWidgets('settings heading keeps its word intact at 320dp and 2x text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: StitchSettingsScreen(
          version: 'v0.2.0',
          enabled: const {},
          onToggle: (_) {},
          onResetStats: () {},
          onPrivacy: () {},
          onBack: () {},
        ),
      ),
    );
    expect(tester.getSize(find.text('Settings')).height, closeTo(48, 1));
    expect(find.text('v0.2.0').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(280, 420), 3.5),
    (const Size(340, 200), 2.0),
    (const Size(340, 200), 3.5),
  ]) {
    testWidgets('home and stats scroll at $size with ${scale}x text', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      Widget app(Widget body) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: const EdgeInsets.only(top: 24, bottom: 24)),
          child: child!,
        ),
        home: Scaffold(body: body),
      );
      await tester.pumpWidget(
        app(_home(canContinue: true, onContinue: () {}, onPlay: (_) {})),
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Settings').hitTestable(), findsOneWidget);
      final daily = find.byKey(const ValueKey('daily-action'));
      await tester.ensureVisible(daily);
      await tester.pumpAndSettle();
      expect(daily.hitTestable(), findsOneWidget);

      await tester.pumpWidget(
        app(StitchStatsScreen(bestTimes: const {}, onBack: () {})),
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Back to Home').hitTestable(), findsOneWidget);
      final time = find.text('Hard');
      await Scrollable.ensureVisible(tester.element(time), alignment: 0.5);
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(Scrollable));
      expect(viewport.overlaps(tester.getRect(time)), isTrue);
    });
  }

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

  testWidgets('updated discard confirmation demands another explicit choice', (
    tester,
  ) async {
    bool? accepted;
    await tester.pumpWidget(
      _dialogApp((context) async {
        accepted = await showStitchDiscardDialog(
          context,
          currentLevel: 'Normal · #084',
          updated: true,
        );
      }),
    );
    await _openDialog(tester);
    expect(find.textContaining('Your progress changed.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(accepted, isNot(true));

    await _openDialog(tester);
    await tester.tap(find.text('Start New'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
  });

  testWidgets('discard actions remain reachable in short Android landscape', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 220));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    bool? accepted;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                accepted = await showStitchDiscardDialog(
                  context,
                  currentLevel: 'Normal #084',
                  updated: true,
                );
              },
              child: const Text('Open dialog'),
            ),
          ),
        ),
      ),
    );
    for (final label in ['Cancel', 'Start New']) {
      await _openDialog(tester);
      expect(tester.takeException(), isNull);
      final action = find.text(label);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action.hitTestable());
      await tester.pumpAndSettle();
      expect(accepted, label == 'Start New' ? isTrue : isNull);
    }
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
    expect(find.text('Privacy Policy'), findsOneWidget);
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

Widget _home({
  required bool canContinue,
  required VoidCallback onContinue,
  required ValueChanged<SudokuDifficulty> onPlay,
  ValueChanged<DateTime>? onDaily,
  DateTime Function() now = DateTime.now,
  DateTime? currentDaily,
  Map<DateTime, String> completedDays = const {},
}) => StitchHomeScreen(
  canContinue: canContinue,
  currentLevel: 'Normal · #084',
  currentTime: '04:52',
  currentFill: 35,
  completedDays: completedDays,
  currentDaily: currentDaily,
  onContinue: onContinue,
  onPlay: onPlay,
  onDaily: onDaily ?? (_) {},
  now: now,
  onStats: () {},
  onSettings: () {},
);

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

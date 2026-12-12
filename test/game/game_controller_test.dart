import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_offline/game/game_controller.dart';
import 'package:sudoku_offline/game/game_snapshot.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';
import 'package:sudoku_offline/game/sudoku_game.dart';
import 'package:sudoku_offline/storage/game_store.dart';

final catalog = SudokuCatalog.fromJson(
  File('assets/puzzles.json').readAsStringSync(),
);
final initial = catalog.newGame();
final next = catalog.newGame('puzzle-002');
final blanks = [
  for (var cell = 0; cell < initial.givens.length; cell++)
    if (initial.givens[cell] == 0) cell,
];

class TestStore implements GameStore {
  TestStore([SudokuGame? game]) : snapshot = encodeGame(game ?? initial);

  String? snapshot;
  Object? readError;
  var reads = 0;
  Future<void> Function(String)? beforeWrite;
  Future<void> Function(String)? beforeReset;
  final writes = <String>[];
  final resets = <String>[];

  @override
  Future<String?> readSnapshot() async {
    reads++;
    final error = readError;
    if (error != null) throw error;
    return snapshot;
  }

  @override
  Future<void> writeSnapshot(String snapshot) async {
    await beforeWrite?.call(snapshot);
    this.snapshot = snapshot;
    writes.add(snapshot);
  }

  @override
  Future<void> resetSnapshot(String snapshot) async {
    await beforeReset?.call(snapshot);
    this.snapshot = snapshot;
    resets.add(snapshot);
  }
}

PlatformException ioFailure() => PlatformException(code: 'storage_io');

Future<GameController> create(TestStore store) async {
  final controller = GameController(catalog: catalog, store: store);
  addTearDown(controller.dispose);
  await controller.ready;
  return controller;
}

void main() {
  test('empty storage starts a new entry without writing', () async {
    final store = TestStore()..snapshot = null;
    final model = await create(store);
    expect(model.state.game, initial);
    expect(model.state.canContinue, isFalse);
    expect(store.writes, isEmpty);
    expect(store.resets, isEmpty);
  });

  test(
    'two Daily dates can use the same board without sharing a session',
    () async {
      final store = TestStore();
      final model = await create(store);
      final firstDay = DateTime(2026, 1, 1);
      final secondDay = DateTime(2026, 4, 11);

      await model.newGame(
        initial,
        nextPuzzleId: initial.puzzleId,
        day: firstDay,
      );
      final firstSession = model.state.session;
      expect(model.state.day, firstDay);

      await model.newGame(
        initial,
        nextPuzzleId: initial.puzzleId,
        day: secondDay,
      );
      expect(model.state.day, secondDay);
      expect(model.state.session, firstSession + 1);
      expect(store.writes, [encodeGame(initial), encodeGame(initial)]);
    },
  );

  test('only confirmed unreadable data can be reset', () async {
    final store = TestStore()..readError = ioFailure();
    final model = await create(store);
    expect(model.state.game, isNull);
    expect(model.state.storageError, isTrue);
    expect(model.state.unreadableSave, isFalse);
    await model.resetUnreadable();
    expect(store.resets, isEmpty);

    store.readError = null;
    store.snapshot = 'broken';
    await model.retry();
    expect(model.state.game, isNull);
    expect(model.state.unreadableSave, isTrue);
    expect(store.snapshot, 'broken');
    expect(store.writes, isEmpty);

    await model.resetUnreadable();
    expect(store.resets, [encodeGame(initial)]);
    expect(model.state.game, initial);
    expect(model.state.session, 1);
    expect(model.state.storageError, isFalse);
  });

  test('a failed reset rereads the existing data without saving', () async {
    final edited = initial.input(blanks.first, 3, noteMode: false);
    final store = TestStore(edited)
      ..readError = const UnreadableSaveException();
    final model = await create(store);
    store.beforeReset = (_) async {
      store.readError = null;
      throw ioFailure();
    };

    await model.resetUnreadable();
    expect(store.resets, isEmpty);
    expect(store.writes, isEmpty);
    expect(store.snapshot, encodeGame(edited));
    expect(model.state.game, edited);
  });

  test('controls from the old session cannot change a replacement', () async {
    final release = Completer<void>();
    final start = Completer<void>();
    final store = TestStore()
      ..beforeWrite = (_) {
        if (!start.isCompleted) start.complete();
        return release.future;
      };
    final model = await create(store);
    final oldSession = model.state.session;
    final replacing = model.newGame(initial, session: oldSession);
    await start.future;
    expect(model.state.game, initial);
    expect(model.state.replacingPuzzle, isTrue);
    final selection = model.select(blanks.first, oldSession);
    final notes = model.toggleNotes(oldSession);
    final digit = model.digit(8, oldSession);
    release.complete();
    await Future.wait([replacing, selection, notes, digit]);
    expect(store.writes, [encodeGame(next)]);
    expect(model.state.selectedCell, isNull);
    expect(model.state.noteMode, isFalse);

    final cell = next.givens.indexOf(0);
    await model.select(cell, model.state.session);
    await model.digit(8, model.state.session);
    expect(model.state.game, next.input(cell, 8, noteMode: false));
  });

  test('unshown edits require a fresh replacement confirmation', () async {
    final start = Completer<void>();
    final release = Completer<void>();
    final store = TestStore()
      ..beforeWrite = (_) {
        if (!start.isCompleted) start.complete();
        return release.future;
      };
    final model = await create(store);
    final cell = blanks.first;
    await model.select(cell);
    final editing = model.digit(3);
    await start.future;
    final session = model.state.session;
    final replacing = model.newGame(
      model.state.game!,
      session: session,
      nextPuzzleId: next.puzzleId,
    );
    release.complete();
    await Future.wait([editing, replacing]);

    final first = model.state.puzzleReplacement!;
    final edited = initial.input(cell, 3, noteMode: false);
    expect(first.expected, edited);
    expect(store.writes, [encodeGame(edited)]);
    await model.digit(5, session);
    await model.confirmPuzzleReplacement(first, session);
    final second = model.state.puzzleReplacement!;
    expect(second, isNot(same(first)));
    await model.confirmPuzzleReplacement(first, session);
    expect(model.state.puzzleReplacement, same(second));
    await model.confirmPuzzleReplacement(second, session);
    expect(model.state.game, next);
    expect(model.state.session, session + 1);
    expect(model.state.puzzleReplacement, isNull);
    expect(store.writes, [
      encodeGame(edited),
      encodeGame(edited.input(cell, 5, noteMode: false)),
      encodeGame(next),
    ]);
  });

  test('a dismissed token cannot confirm a later request', () async {
    final edited = initial.input(blanks.first, 3, noteMode: false);
    final store = TestStore(edited);
    final model = await create(store);
    final session = model.state.session;
    await model.newGame(initial, session: session, nextPuzzleId: next.puzzleId);
    final first = model.state.puzzleReplacement!;
    await model.dismissPuzzleReplacement(first, session);
    await model.newGame(initial, session: session, nextPuzzleId: next.puzzleId);
    final second = model.state.puzzleReplacement!;
    await model.confirmPuzzleReplacement(first, session);
    expect(second, isNot(same(first)));
    expect(model.state.puzzleReplacement, same(second));
    expect(store.writes, isEmpty);
    expect(model.state.game, edited);
  });

  test('confirm consumes the token before its only write completes', () async {
    final edited = initial.input(blanks.first, 3, noteMode: false);
    final start = Completer<void>();
    final release = Completer<void>();
    final store = TestStore(edited)
      ..beforeWrite = (_) {
        if (!start.isCompleted) start.complete();
        return release.future;
      };
    final model = await create(store);
    final session = model.state.session;
    await model.newGame(initial, session: session, nextPuzzleId: next.puzzleId);
    final request = model.state.puzzleReplacement!;
    final confirmed = model.confirmPuzzleReplacement(request, session);
    await start.future;
    expect(model.state.game, edited);
    expect(model.state.replacingPuzzle, isTrue);
    expect(model.state.puzzleReplacement, isNull);
    final duplicate = model.confirmPuzzleReplacement(request, session);
    final dismiss = model.dismissPuzzleReplacement(request, session);
    release.complete();
    await Future.wait([confirmed, duplicate, dismiss]);
    expect(store.writes, [encodeGame(next)]);
    expect(model.state.session, session + 1);
    expect(model.state.replacingPuzzle, isFalse);
  });

  test('queued edits cannot change a just completed puzzle', () async {
    const solution =
        '451876932678293154923514786395741268216385479847962513162437895539128647784659321';
    final cell = blanks.first;
    final digits = solution.codeUnits.map((digit) => digit - 48).toList();
    final almost = initial.copyWith(values: digits..[cell] = 0);
    final store = TestStore(almost);
    final model = await create(store);
    await model.select(cell);
    final digit = int.parse(solution[cell]);
    await model.digit(digit % 9 + 1);
    await model.undo();
    expect(model.state.game, almost);
    store.writes.clear();

    final writing = Completer<void>();
    final release = Completer<void>();
    store.beforeWrite = (_) async {
      if (!writing.isCompleted) {
        writing.complete();
        await release.future;
      }
    };
    final finish = model.digit(digit);
    await writing.future;
    final queued = [model.digit(2), model.erase(), model.undo()];
    release.complete();
    await Future.wait([finish, ...queued]);
    await model.undo();

    final completed = almost.input(cell, digit, noteMode: false);
    expect(model.state.game, completed);
    expect(model.state.game!.isComplete, isTrue);
    expect(model.state.canContinue, isFalse);
    expect(store.writes, [encodeGame(completed)]);
  });

  test('rapid input persists each board before publishing it', () async {
    final store = TestStore();
    final model = await create(store);
    final observedAtWrite = <SudokuGame>[];
    store.beforeWrite = (_) async => observedAtWrite.add(model.state.game!);
    final first = initial.input(blanks[0], 2, noteMode: false);
    final second = first.input(blanks[1], 4, noteMode: false);
    await Future.wait([
      model.select(blanks[0]),
      model.digit(2),
      model.select(blanks[1]),
      model.digit(4),
    ]);
    expect(observedAtWrite, [initial, first]);
    expect(store.writes, [encodeGame(first), encodeGame(second)]);
    expect(model.state.game, second);
  });

  test(
    'retries the same candidate and replays queued edits exactly once',
    () async {
      final start = Completer<void>();
      final release = Completer<void>();
      final store = TestStore();
      final submitted = <String>[];
      store.beforeWrite = (snapshot) async {
        submitted.add(snapshot);
        if (submitted.length == 1) {
          start.complete();
          await release.future;
        }
        if ([1, 2, 4].contains(submitted.length)) throw ioFailure();
      };
      final model = await create(store);
      await model.select(blanks[0]);
      final firstEdit = model.digit(2);
      await start.future;
      final rest = Future.wait([
        model.select(blanks[1]),
        model.toggleNotes(),
        model.digit(5),
        model.select(blanks[2]),
        model.toggleNotes(),
        model.digit(3),
      ]);
      release.complete();
      await firstEdit;
      await rest;
      expect(model.state.game, initial);
      expect(model.state.storageError, isTrue);
      await model.resetUnreadable();
      expect(store.resets, isEmpty);
      await model.retry();
      expect(model.state.storageError, isTrue);
      expect(store.writes, isEmpty);
      await model.retry();
      final first = initial.input(blanks[0], 2, noteMode: false);
      final second = first.input(blanks[1], 5, noteMode: true);
      final third = second.input(blanks[2], 3, noteMode: false);
      expect(model.state.storageError, isTrue);
      expect(store.writes, [encodeGame(first)]);
      await model.retry();
      expect(store.writes, [
        encodeGame(first),
        encodeGame(second),
        encodeGame(third),
      ]);
      expect(submitted, [
        encodeGame(first),
        encodeGame(first),
        encodeGame(first),
        encodeGame(second),
        encodeGame(second),
        encodeGame(third),
      ]);
      expect(model.state.game, third);
      expect(model.state.selectedCell, blanks[2]);
      expect(model.state.noteMode, isFalse);
      expect(model.state.storageError, isFalse);
    },
  );

  test('retrying a replacement drops queued old-session actions', () async {
    final store = TestStore();
    var attempts = 0;
    store.beforeWrite = (_) async {
      if (++attempts == 1) throw ioFailure();
    };
    final model = await create(store);
    final session = model.state.session;
    await model.newGame(initial, session: session);
    await model.select(blanks.first, session);
    await model.toggleNotes(session);
    await model.digit(8, session);
    await model.retry();
    expect(store.writes, [encodeGame(next)]);
    expect(model.state.session, session + 1);
    expect(model.state.selectedCell, isNull);
    expect(model.state.noteMode, isFalse);
    final cell = next.givens.indexOf(0);
    await model.select(cell, model.state.session);
    await model.digit(8, model.state.session);
    expect(model.state.game, next.input(cell, 8, noteMode: false));
  });

  test(
    'rejects an unknown puzzle and starts a requested known puzzle',
    () async {
      final store = TestStore();
      final model = await create(store);
      final session = model.state.session;
      await model.newGame(initial, session: session, nextPuzzleId: 'unknown');
      expect(store.writes, isEmpty);
      await model.newGame(initial, session: session, nextPuzzleId: 'hard-031');
      final target = catalog.newGame('hard-031');
      expect(store.writes, [encodeGame(target)]);
      expect(model.state.game, target);
      expect(model.state.session, session + 1);
    },
  );

  test('retry reads saved progress without writing a default board', () async {
    final edited = initial.input(blanks.first, 5, noteMode: false);
    final store = TestStore(edited)..readError = ioFailure();
    final model = await create(store);
    expect(model.state.game, isNull);
    expect(model.state.storageError, isTrue);
    store.readError = null;
    await model.retry();
    expect(model.state.game, edited);
    expect(model.state.storageError, isFalse);
    expect(store.writes, isEmpty);
    expect(store.snapshot, encodeGame(edited));
    await model.continueGame(model.state.session);
    await model.select(blanks.first);
    await model.toggleNotes();
    await model.showEntry(model.state.session);
    expect(model.state.showingGame, isFalse);
    expect(model.state.canContinue, isTrue);
    expect(model.state.selectedCell, blanks.first);
    expect(model.state.noteMode, isTrue);
  });

  test(
    'reselecting an untouched puzzle changes session without a write',
    () async {
      final store = TestStore();
      final model = await create(store);
      final session = model.state.session;
      await model.newGame(
        initial,
        session: session,
        nextPuzzleId: initial.puzzleId,
      );
      expect(model.state.session, session + 1);
      expect(model.state.game, initial);
      expect(model.state.showingGame, isTrue);
      expect(store.writes, isEmpty);
    },
  );

  test(
    'disposal lets the active write settle without publishing or replay',
    () async {
      final started = Completer<void>();
      final release = Completer<void>();
      final store = TestStore()
        ..beforeWrite = (_) async {
          if (!started.isCompleted) started.complete();
          await release.future;
        };
      final model = GameController(catalog: catalog, store: store);
      await model.ready;
      var notifications = 0;
      model.addListener(() => notifications++);
      await model.select(blanks.first);
      final writing = model.digit(3);
      await started.future;
      final later = model.digit(8);
      model.dispose();
      release.complete();
      await Future.wait([writing, later]);

      final persisted = initial.input(blanks.first, 3, noteMode: false);
      expect(store.writes, [encodeGame(persisted)]);
      expect(store.snapshot, encodeGame(persisted));
      expect(model.state.game, initial);
      expect(notifications, 1);
    },
  );

  test('a failed reset does not issue another read after disposal', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    final store = TestStore()
      ..readError = const UnreadableSaveException()
      ..beforeReset = (_) async {
        started.complete();
        await release.future;
        throw ioFailure();
      };
    final model = GameController(catalog: catalog, store: store);
    await model.ready;
    final resetting = model.resetUnreadable();
    await started.future;
    model.dispose();
    release.complete();
    await resetting;

    expect(store.reads, 1);
    expect(store.resets, isEmpty);
    expect(store.snapshot, encodeGame(initial));
  });
}

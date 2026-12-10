import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../storage/game_store.dart';
import 'game_snapshot.dart';
import 'puzzle_catalog.dart';
import 'sudoku_game.dart';

final class PuzzleReplacement {
  const PuzzleReplacement(this.puzzleId, this.expected);

  final String puzzleId;
  final SudokuGame expected;
}

@immutable
final class SudokuState {
  const SudokuState({
    this.game,
    this.selectedCell,
    this.noteMode = false,
    this.storageError = false,
    this.unreadableSave = false,
    this.session = 0,
    this.puzzleReplacement,
    this.replacingPuzzle = false,
    this.showingGame = false,
  });

  final SudokuGame? game;
  final int? selectedCell;
  final bool noteMode;
  final bool storageError;
  final bool unreadableSave;
  final int session;
  final PuzzleReplacement? puzzleReplacement;
  final bool replacingPuzzle;
  final bool showingGame;

  bool get canContinue {
    final current = game;
    return current != null && current.hasProgress && !current.isComplete;
  }

  SudokuState _copyWith({
    SudokuGame? game,
    int? selectedCell,
    bool? noteMode,
    bool? storageError,
    PuzzleReplacement? puzzleReplacement,
    bool clearPuzzleReplacement = false,
    bool? replacingPuzzle,
    bool? showingGame,
  }) => SudokuState(
    game: game ?? this.game,
    selectedCell: selectedCell ?? this.selectedCell,
    noteMode: noteMode ?? this.noteMode,
    storageError: storageError ?? this.storageError,
    unreadableSave: unreadableSave,
    session: session,
    puzzleReplacement: clearPuzzleReplacement
        ? null
        : puzzleReplacement ?? this.puzzleReplacement,
    replacingPuzzle: replacingPuzzle ?? this.replacingPuzzle,
    showingGame: showingGame ?? this.showingGame,
  );
}

final class GameController extends ChangeNotifier {
  GameController({required SudokuCatalog catalog, required GameStore store})
    : _catalog = catalog,
      _store = store {
    ready = _enqueue(_loadGame);
  }

  final SudokuCatalog _catalog;
  final GameStore _store;
  final _waitingEdits = Queue<Future<void> Function()>();
  Future<void> _tail = Future<void>.value();
  SudokuState? _pendingSave;
  SudokuState _state = const SudokuState();
  bool _disposed = false;

  SudokuState get state => _state;
  late final Future<void> ready;

  Future<void> continueGame(int session) => _change(session, (state, _) {
    return state.canContinue && !state.showingGame
        ? state._copyWith(showingGame: true)
        : state;
  });

  Future<void> showEntry(int session) => _change(session, (state, _) {
    return state.showingGame ? state._copyWith(showingGame: false) : state;
  });

  Future<void> select(int cell, [int? session]) => _change(session, (
    state,
    game,
  ) {
    if (cell < 0 || cell >= game.values.length || cell == state.selectedCell) {
      return state;
    }
    return state._copyWith(selectedCell: cell);
  });

  Future<void> digit(int digit, [int? session]) =>
      _change(session, (state, game) {
        final cell = state.selectedCell;
        if (cell == null) return state;
        final edited = game.input(cell, digit, noteMode: state.noteMode);
        return identical(game, edited) ? state : state._copyWith(game: edited);
      });

  Future<void> toggleNotes([int? session]) => _change(
    session,
    (state, _) => state._copyWith(noteMode: !state.noteMode),
  );

  Future<void> erase([int? session]) => _change(session, (state, game) {
    final cell = state.selectedCell;
    if (cell == null) return state;
    final edited = game.erase(cell);
    return identical(game, edited) ? state : state._copyWith(game: edited);
  });

  Future<void> undo([int? session]) => _change(session, (state, game) {
    final edited = game.undo();
    return identical(game, edited) ? state : state._copyWith(game: edited);
  });

  Future<void> newGame(
    SudokuGame expected, {
    int? session,
    String? nextPuzzleId,
  }) => _change(session, (state, game) {
    final ids = _catalog.ids;
    final nextId =
        nextPuzzleId ?? ids[(ids.indexOf(game.puzzleId) + 1) % ids.length];
    if (!ids.contains(nextId)) return state;
    return _replacePuzzle(state, game, PuzzleReplacement(nextId, expected));
  });

  Future<void> confirmPuzzleReplacement(
    PuzzleReplacement replacement,
    int session,
  ) => _change(session, (state, game) {
    return identical(state.puzzleReplacement, replacement)
        ? _replacePuzzle(state, game, replacement)
        : state;
  });

  Future<void> dismissPuzzleReplacement(
    PuzzleReplacement replacement,
    int session,
  ) => _change(session, (state, _) {
    return identical(state.puzzleReplacement, replacement)
        ? state._copyWith(clearPuzzleReplacement: true)
        : state;
  });

  SudokuState _replacePuzzle(
    SudokuState state,
    SudokuGame game,
    PuzzleReplacement replacement,
  ) {
    if (game != replacement.expected) {
      return state._copyWith(
        puzzleReplacement: PuzzleReplacement(replacement.puzzleId, game),
      );
    }
    return SudokuState(
      game: _catalog.newGame(replacement.puzzleId),
      session: state.session + 1,
      showingGame: true,
    );
  }

  Future<void> retry() => _enqueue(() async {
    if (!_state.storageError) return;
    final pending = _pendingSave;
    if (pending == null) {
      await _loadGame();
      return;
    }

    await _saveGame(pending);
    while (!_disposed && _pendingSave == null && _waitingEdits.isNotEmpty) {
      await _waitingEdits.removeFirst()();
    }
  });

  Future<void> resetUnreadable() => _enqueue(() async {
    final current = _state;
    if (!current.unreadableSave) return;

    final game = _catalog.newGame();
    try {
      await _store.resetSnapshot(encodeGame(game));
      _publish(SudokuState(game: game, session: current.session + 1));
    } on Exception {
      await _loadGame();
    }
  });

  Future<void> _change(
    int? session,
    SudokuState Function(SudokuState, SudokuGame) update,
  ) {
    final expectedSession = session ?? _state.session;

    Future<void> edit() async {
      final current = _state;
      final game = current.game;
      if (game == null ||
          current.storageError ||
          current.session != expectedSession) {
        return;
      }

      final next = update(current, game);
      if (next.game == game) {
        _publish(next);
      } else {
        await _saveGame(next);
      }
    }

    return _enqueue(() async {
      if (_pendingSave == null) {
        await edit();
      } else {
        _waitingEdits.addLast(edit);
      }
    });
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final future = _tail.then((_) async {
      if (!_disposed) await action();
    });
    _tail = future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  }

  Future<void> _loadGame() async {
    if (_disposed) return;
    final session = _state.session;
    try {
      final snapshot = await _store.readSnapshot();
      final game = snapshot == null
          ? _catalog.newGame()
          : decodeGame(snapshot, _catalog);
      if (game == null) throw const UnreadableSaveException();
      _publish(SudokuState(game: game, session: session));
    } on UnreadableSaveException {
      _publish(
        SudokuState(storageError: true, unreadableSave: true, session: session),
      );
    } on Exception {
      _publish(SudokuState(storageError: true, session: session));
    }
  }

  Future<void> _saveGame(SudokuState next) async {
    final current = _state;
    if (current.session != next.session) {
      _publish(
        current._copyWith(clearPuzzleReplacement: true, replacingPuzzle: true),
      );
    }

    try {
      await _store.writeSnapshot(encodeGame(next.game!));
      _pendingSave = null;
      _publish(next);
    } on Exception {
      _pendingSave = next;
      _publish(_state._copyWith(storageError: true));
    }
  }

  void _publish(SudokuState next) {
    if (_disposed || identical(_state, next)) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _waitingEdits.clear();
    super.dispose();
  }
}

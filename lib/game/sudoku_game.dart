const sudokuHistoryLimit = 200;

final class SudokuMove {
  const SudokuMove(this.cell, this.value, this.notes);

  final int cell;
  final int value;
  final int notes;

  @override
  bool operator ==(Object other) =>
      other is SudokuMove &&
      cell == other.cell &&
      value == other.value &&
      notes == other.notes;

  @override
  int get hashCode => Object.hash(cell, value, notes);
}

final class SudokuGame {
  SudokuGame({
    required String puzzleId,
    required List<int> givens,
    required List<int> values,
    required List<int> notes,
    List<SudokuMove> history = const [],
    bool historyWasDamaged = false,
  }) : this._(
         puzzleId,
         List.unmodifiable(givens),
         List.unmodifiable(values),
         List.unmodifiable(notes),
         List.unmodifiable(history),
         historyWasDamaged,
       );

  SudokuGame._(
    this.puzzleId,
    this.givens,
    this.values,
    this.notes,
    this.history,
    this.historyWasDamaged,
  );

  final String puzzleId;
  final List<int> givens;
  final List<int> values;
  final List<int> notes;
  final List<SudokuMove> history;
  final bool historyWasDamaged;

  static final _units = [
    for (var unit = 0; unit < 9; unit++) ...[
      List.generate(9, (column) => unit * 9 + column),
      List.generate(9, (row) => row * 9 + unit),
      List.generate(
        9,
        (offset) =>
            unit ~/ 3 * 27 + unit % 3 * 3 + offset ~/ 3 * 9 + offset % 3,
      ),
    ],
  ];

  Set<int> get conflicts {
    final conflicts = <int>{};
    for (final unit in _units) {
      final seen = List.filled(10, -1);
      for (final cell in unit) {
        final digit = values[cell];
        if (digit == 0) continue;
        final previous = seen[digit];
        if (previous >= 0) {
          conflicts.add(previous);
          conflicts.add(cell);
        }
        seen[digit] = cell;
      }
    }
    return conflicts;
  }

  bool get isComplete => !values.contains(0) && conflicts.isEmpty;

  bool get hasProgress =>
      history.isNotEmpty ||
      !_sameItems(values, givens) ||
      notes.any((note) => note != 0);

  SudokuGame input(int cell, int digit, {required bool noteMode}) {
    if (!_canEdit(cell) || digit < 1 || digit > 9) return this;
    if (!noteMode) return _edit(cell, digit, 0);
    if (values[cell] != 0) return this;
    return _edit(cell, 0, notes[cell] ^ (1 << digit));
  }

  SudokuGame erase(int cell) => _canEdit(cell) ? _edit(cell, 0, 0) : this;

  SudokuGame undo() {
    if (history.isEmpty) return this;
    final move = history.last;
    return _withCell(
      move.cell,
      move.value,
      move.notes,
      history.sublist(0, history.length - 1),
    );
  }

  SudokuGame copyWith({
    List<int>? values,
    List<int>? notes,
    List<SudokuMove>? history,
    bool? historyWasDamaged,
  }) => SudokuGame._(
    puzzleId,
    givens,
    values == null ? this.values : List.unmodifiable(values),
    notes == null ? this.notes : List.unmodifiable(notes),
    history == null ? this.history : List.unmodifiable(history),
    historyWasDamaged ?? this.historyWasDamaged,
  );

  bool _canEdit(int cell) =>
      cell >= 0 && cell < givens.length && givens[cell] == 0 && !isComplete;

  SudokuGame _edit(int cell, int value, int noteMask) {
    if (values[cell] == value && notes[cell] == noteMask) return this;
    final drop = history.length - sudokuHistoryLimit + 1;
    final updatedHistory = [
      ...(drop > 0 ? history.skip(drop) : history),
      SudokuMove(cell, values[cell], notes[cell]),
    ];
    return _withCell(cell, value, noteMask, updatedHistory);
  }

  SudokuGame _withCell(
    int cell,
    int value,
    int noteMask,
    List<SudokuMove> updatedHistory,
  ) => copyWith(
    values: List.of(values)..[cell] = value,
    notes: List.of(notes)..[cell] = noteMask,
    history: updatedHistory,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SudokuGame &&
          puzzleId == other.puzzleId &&
          _sameItems(givens, other.givens) &&
          _sameItems(values, other.values) &&
          _sameItems(notes, other.notes) &&
          _sameItems(history, other.history) &&
          historyWasDamaged == other.historyWasDamaged;

  @override
  int get hashCode => Object.hash(
    puzzleId,
    Object.hashAll(givens),
    Object.hashAll(values),
    Object.hashAll(notes),
    Object.hashAll(history),
    historyWasDamaged,
  );
}

bool _sameItems<T>(List<T> first, List<T> second) {
  if (identical(first, second)) return true;
  if (first.length != second.length) return false;
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}

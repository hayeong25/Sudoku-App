import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'puzzle_catalog.dart';
import 'sudoku_game.dart';

const _snapshotSizeLimit = 4096;
final _decimalDigitPattern = RegExp(r'^\p{Nd}$', unicode: true);

String encodeGame(SudokuGame game) {
  final board = [
    '2',
    game.puzzleId,
    game.values.join(),
    game.notes.join(','),
  ].join('|');
  final history = game.history
      .map((move) {
        final record = '${move.cell}:${move.value}:${move.notes}';
        return move.groupSize == 1 ? record : '$record:${move.groupSize}';
      })
      .join(',');
  return '$board|${_checksum(board)}|${_checksum('$board|$history')}|$history';
}

SudokuGame? decodeGame(String snapshot, SudokuCatalog catalog) {
  final oversized = snapshot.length > _snapshotSizeLimit;
  if (oversized && !snapshot.startsWith('2|')) return null;

  final legacy = snapshot.startsWith('1|');
  final parts = _splitSnapshot(
    oversized ? snapshot.substring(0, _snapshotSizeLimit) : snapshot,
    legacy ? 5 : 7,
  );
  if (legacy ? parts.length != 5 : parts.first != '2' || parts.length < 5) {
    return null;
  }
  if (!catalog.ids.contains(parts[1])) return null;

  final board = parts.take(4).join('|');
  if (!legacy && _checksum(board) != parts[4]) return null;

  final game = catalog.newGame(parts[1]);
  final grid = parts[2];
  final encodedNotes = parts[3].split(',');
  if (grid.length != game.givens.length || encodedNotes.length != grid.length) {
    return null;
  }

  final values = <int>[];
  final notes = <int>[];
  for (var cell = 0; cell < grid.length; cell++) {
    final given = game.givens[cell];
    final value = grid.codeUnitAt(cell) - 48;
    final note = _parseInt(encodedNotes[cell]);
    if (note == null ||
        (given != 0 && value != given) ||
        !_validCellState(value, note)) {
      return null;
    }
    values.add(value);
    notes.add(note);
  }

  final restored = game.copyWith(values: values, notes: notes);
  List<SudokuMove>? history;
  if (legacy) {
    history = _decodeHistory(parts[4], restored, verifyLegacyStart: true);
  } else if (!oversized &&
      parts.length == 7 &&
      _checksum('$board|${parts[6]}') == parts[5]) {
    history = _decodeHistory(parts[6], restored);
  }
  return restored.copyWith(
    history: history ?? const [],
    historyWasDamaged: history == null,
  );
}

List<String> _splitSnapshot(String source, int limit) {
  final parts = <String>[];
  var start = 0;
  while (parts.length < limit - 1) {
    final end = source.indexOf('|', start);
    if (end < 0) break;
    parts.add(source.substring(start, end));
    start = end + 1;
  }
  parts.add(source.substring(start));
  return parts;
}

List<SudokuMove>? _decodeHistory(
  String encoded,
  SudokuGame game, {
  bool verifyLegacyStart = false,
}) {
  if (encoded.isEmpty) return const [];
  final records = encoded.split(',');
  if (records.length > sudokuHistoryLimit) return null;

  final history = <SudokuMove>[];
  for (final record in records) {
    final fields = record.split(':');
    final grouped = fields.length == 4 && !verifyLegacyStart;
    if (fields.length != 3 && !grouped) return null;
    final cell = _parseInt(fields[0]);
    final value = _parseInt(fields[1]);
    final notes = _parseInt(fields[2]);
    final groupSize = grouped ? _parseInt(fields[3]) : 1;
    if (cell == null ||
        cell < 0 ||
        cell >= game.givens.length ||
        game.givens[cell] != 0 ||
        value == null ||
        notes == null ||
        groupSize == null ||
        (grouped && (groupSize < 2 || groupSize > sudokuMoveGroupLimit)) ||
        !_validCellState(value, notes)) {
      return null;
    }
    history.add(SudokuMove(cell, value, notes, groupSize: groupSize));
  }

  final values = game.values.toList();
  final notes = game.notes.toList();
  for (var end = history.length; end > 0;) {
    final last = history[end - 1];
    final start = end - last.groupSize;
    if (start < 0) return null;
    if (last.groupSize > 1) {
      final digit = values[last.cell];
      if (digit == 0 || digit == last.value) return null;
      final bit = 1 << digit;
      final seen = {last.cell};
      for (var index = start; index < end - 1; index++) {
        final peer = history[index];
        if (peer.groupSize != 1 ||
            !seen.add(peer.cell) ||
            !SudokuGame.sharesUnit(last.cell, peer.cell) ||
            peer.value != 0 ||
            values[peer.cell] != 0 ||
            peer.notes & bit == 0 ||
            peer.notes & ~bit != notes[peer.cell]) {
          return null;
        }
      }
    }
    for (var index = end - 1; index >= start; index--) {
      final move = history[index];
      final value = values[move.cell];
      final note = notes[move.cell];
      if (note == move.notes && value == move.value) return null;
      if (note != 0) {
        final changed = note ^ move.notes;
        if (move.value != 0 || changed == 0 || changed & (changed - 1) != 0) {
          return null;
        }
      }
      values[move.cell] = move.value;
      notes[move.cell] = move.notes;
    }
    if (!values.contains(0) && game.copyWith(values: values).isComplete) {
      return null;
    }
    end = start;
  }
  if (verifyLegacyStart && history.length < sudokuHistoryLimit) {
    for (var cell = 0; cell < values.length; cell++) {
      if (values[cell] != game.givens[cell] || notes[cell] != 0) return null;
    }
  }
  return history;
}

bool _validCellState(int value, int notes) =>
    value >= 0 &&
    value <= 9 &&
    notes >= 0 &&
    notes <= 1022 &&
    notes.isEven &&
    (value == 0 || notes == 0);

int? _parseInt(String text) {
  if (text.isEmpty) return null;
  final first = text.codeUnitAt(0);
  final negative = first == 45;
  final start = negative || first == 43 ? 1 : 0;
  if (start == text.length) return null;
  final limit = negative ? 2147483648 : 2147483647;

  var number = 0;
  for (var index = start; index < text.length; index++) {
    final unit = text.codeUnitAt(index);
    final digit = unit >= 48 && unit <= 57 ? unit - 48 : _unicodeDigit(unit);
    if (digit == null) return null;
    number = number * 10 + digit;
    if (number > limit) return null;
  }
  return negative ? -number : number;
}

int? _unicodeDigit(int unit) {
  if (!_decimalDigitPattern.hasMatch(String.fromCharCode(unit))) return null;
  // Kotlin/JVM parses decimal digits by UTF-16 code unit.
  var start = unit;
  while (_decimalDigitPattern.hasMatch(String.fromCharCode(start - 1))) {
    start--;
  }
  return (unit - start) % 10;
}

String _checksum(String source) =>
    sha256.convert(utf8.encode(source)).toString();

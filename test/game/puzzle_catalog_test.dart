import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_offline/game/puzzle_catalog.dart';

Map<String, String> kotlinPuzzles() {
  final rules = File('app/src/main/java/dev/sudoku/offline/SudokuGame.kt')
      .readAsStringSync();
  final generated = File(
    'app/src/main/java/dev/sudoku/offline/PuzzleCatalog.kt',
  ).readAsStringSync();
  final legacyPattern = RegExp(r'"(puzzle-\d{3})"\s+to\s+\(([\s\S]*?)\n\s*\)');
  final digitPattern = RegExp(r'"(\d+)"');
  final grids = {
    for (final match in legacyPattern.allMatches(rules))
      match.group(1)!: digitPattern
          .allMatches(match.group(2)!)
          .map((part) => part.group(1))
          .join(),
  };
  final difficultyPattern = RegExp(
    r'SudokuDifficulty\.(EASY|MEDIUM|HARD) to listOf\(([\s\S]*?)\n\s*\)',
  );
  for (final group in difficultyPattern.allMatches(generated)) {
    final difficulty = group.group(1)!.toLowerCase();
    final digits = digitPattern.allMatches(group.group(2)!).toList();
    expect(digits, hasLength(100));
    for (var index = 0; index < digits.length; index++) {
      final number = (index + 1).toString().padLeft(3, '0');
      grids['$difficulty-$number'] = digits[index].group(1)!;
    }
  }
  return grids;
}

void main() {
  test('all bundled identifiers and givens match the Kotlin catalog', () {
    const asset = 'assets/puzzles.json';
    final expected = kotlinPuzzles();
    expect(expected, hasLength(303));
    expect(
      File(asset).existsSync(),
      isTrue,
      reason: 'Catalog asset is missing',
    );
    final actual = jsonDecode(File(asset).readAsStringSync()) as Map;
    expect(actual.keys, orderedEquals(expected.keys));
    expect(actual, expected);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test('daily puzzles follow the published 100-day calendar', () async {
    final catalog = await SudokuCatalog.load();
    final dates = {
      DateTime.utc(2025, 12, 31): 'hard-100',
      DateTime.utc(2026, 1, 1): 'hard-001',
      DateTime.utc(2026, 4, 10, 23, 59): 'hard-100',
      DateTime(2026, 4, 11, 0, 1): 'hard-001',
      DateTime.utc(2026, 4, 11, 23, 59): 'hard-001',
    };
    for (final entry in dates.entries) {
      expect(catalog.dailyId(entry.key), entry.value, reason: '${entry.key}');
    }
  });

  test('all published puzzle IDs retain their difficulty', () async {
    final catalog = await SudokuCatalog.load();
    for (final id in ['puzzle-001', 'puzzle-002', 'puzzle-003']) {
      expect(catalog.difficultyFor(id), SudokuDifficulty.medium, reason: id);
    }
    for (final tier in SudokuDifficulty.values) {
      for (var number = 1; number <= 100; number++) {
        final id = '${tier.name}-${number.toString().padLeft(3, '0')}';
        expect(catalog.difficultyFor(id), tier, reason: id);
      }
    }
  });

  test(
    'all 303 bundled puzzles have distinct starts and one solution',
    () async {
      final catalog = await SudokuCatalog.load();
      final starts = <String>{};
      for (final id in catalog.ids) {
        final game = catalog.newGame(id);
        expect(game.givens, hasLength(81));
        expect(game.givens, contains(0), reason: id);
        expect(starts.add(game.givens.join()), isTrue, reason: id);
        expect(game.values, game.givens, reason: id);
        expect(game.notes, everyElement(0), reason: id);
        expect(game.conflicts, isEmpty, reason: id);
        expect(countSolutions(game.givens), 1, reason: id);
      }
      expect(starts, hasLength(303));
    },
  );

  test(
    'each difficulty starts in its tier and wraps after 100 puzzles',
    () async {
      final catalog = await SudokuCatalog.load();
      for (final tier in SudokuDifficulty.values) {
        final first = catalog.nextId(tier, 'puzzle-001');
        expect(first, startsWith('${tier.name}-'));
        expect(catalog.ids, contains(first));
        final played = <String>{};
        var current = first;
        for (var index = 0; index < 100; index++) {
          expect(played.add(current), isTrue, reason: current);
          final index = int.parse(current.split('-').last);
          final next = (index % 100 + 1).toString().padLeft(3, '0');
          current = catalog.nextId(tier, current);
          expect(current, '${tier.name}-$next');
        }
        expect(current, first);
      }
    },
  );

  test('new games preserve catalog data and reject unknown IDs', () async {
    final catalog = await SudokuCatalog.load();
    final game = catalog.newGame();
    expect(game.puzzleId, 'puzzle-001');
    expect(() => catalog.ids[0] = 'unknown', throwsUnsupportedError);
    expect(() => game.givens[0] = 9, throwsUnsupportedError);
    expect(() => catalog.newGame('unknown'), throwsArgumentError);
    expect(catalog.newGame().givens[0], 0);
  });
  test('unordered JSON cannot change the default or legacy order', () {
    final expected = kotlinPuzzles();
    final reordered = Map.fromEntries(expected.entries.toList().reversed);
    final catalog = SudokuCatalog.fromJson(jsonEncode(reordered));
    expect(catalog.ids, orderedEquals(expected.keys));
    expect(catalog.newGame().puzzleId, 'puzzle-001');
  });

  test('malformed catalogs cannot start a game', () {
    final expected = kotlinPuzzles();
    final malformed = [
      {'unexpected': '0' * 81, ...expected}..remove('puzzle-001'),
      {...expected, 'puzzle-001': '0' * 80 + '\n'},
      {...expected, 'puzzle-001': 0},
    ];
    for (final catalog in malformed) {
      expect(
        () => SudokuCatalog.fromJson(jsonEncode(catalog)),
        throwsFormatException,
      );
    }
  });
}

int countSolutions(List<int> givens) {
  final grid = [...givens];
  final rows = List.filled(9, 0);
  final columns = List.filled(9, 0);
  final boxes = List.filled(9, 0);
  int box(int cell) => cell ~/ 27 * 3 + cell % 9 ~/ 3;
  for (var cell = 0; cell < grid.length; cell++) {
    if (grid[cell] == 0) continue;
    final digit = 1 << (grid[cell] - 1);
    final row = cell ~/ 9;
    final column = cell % 9;
    final square = box(cell);
    if (((rows[row] | columns[column] | boxes[square]) & digit) != 0) return 0;
    rows[row] |= digit;
    columns[column] |= digit;
    boxes[square] |= digit;
  }

  var solutions = 0;
  void search() {
    var best = -1;
    var bestMask = 0;
    var bestCount = 10;
    for (var cell = 0; cell < grid.length; cell++) {
      if (grid[cell] != 0) continue;
      final occupied = rows[cell ~/ 9] | columns[cell % 9] | boxes[box(cell)];
      final mask = 0x1ff & ~occupied;
      if (mask == 0) return;
      var count = 0;
      for (var bits = mask; bits != 0; bits &= bits - 1) {
        count++;
      }
      if (count < bestCount) {
        best = cell;
        bestMask = mask;
        bestCount = count;
      }
    }
    if (best < 0) {
      solutions++;
      return;
    }

    final row = best ~/ 9;
    final column = best % 9;
    final square = box(best);
    for (var bits = bestMask; bits != 0 && solutions < 2; bits &= bits - 1) {
      final digit = bits & -bits;
      grid[best] = digit.bitLength;
      rows[row] |= digit;
      columns[column] |= digit;
      boxes[square] |= digit;
      search();
      grid[best] = 0;
      rows[row] ^= digit;
      columns[column] ^= digit;
      boxes[square] ^= digit;
    }
  }

  search();
  return solutions;
}

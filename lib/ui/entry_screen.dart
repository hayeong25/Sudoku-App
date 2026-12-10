import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/puzzle_catalog.dart';
import 'sudoku_dialogs.dart';

final class EntryScreen extends StatelessWidget {
  const EntryScreen({
    required this.canContinue,
    required this.onContinue,
    required this.onChooseDifficulty,
    required this.onShowPrivacy,
    super.key,
  });

  final bool canContinue;
  final VoidCallback onContinue;
  final ValueChanged<SudokuDifficulty> onChooseDifficulty;
  final VoidCallback onShowPrivacy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 400;
        final spacing = compact ? 12.0 : 20.0;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: spacing),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 416),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!compact) ...[
                    _EntryBoardArt(
                      height: constraints.maxHeight < 580 ? 100 : 144,
                    ),
                    const SizedBox(height: 12),
                  ],
                  Semantics(
                    header: true,
                    child: Text(
                      'Sudoku',
                      style:
                          (compact
                                  ? theme.textTheme.headlineMedium
                                  : theme.textTheme.displayMedium)
                              ?.copyWith(
                                fontFamily: 'serif',
                                fontWeight: FontWeight.w600,
                              ),
                    ),
                  ),
                  SizedBox(height: spacing),
                  if (canContinue) ...[
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: _buttonShape,
                      ),
                      onPressed: onContinue,
                      child: const Text('Continue'),
                    ),
                    SizedBox(height: spacing),
                  ],
                  Semantics(
                    header: true,
                    child: Text(
                      'Choose a difficulty',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final difficulty in SudokuDifficulty.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DifficultyButton(
                        difficulty: difficulty,
                        onPressed: () => onChooseDifficulty(difficulty),
                      ),
                    ),
                  SizedBox(height: spacing / 2),
                  Center(
                    child: TextButton(
                      onPressed: onShowPrivacy,
                      child: const Text('Privacy policy'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class StorageScreen extends StatelessWidget {
  const StorageScreen({
    required this.state,
    required this.onRetry,
    required this.onReset,
    required this.onShowPrivacy,
    super.key,
  });

  final SudokuState state;
  final VoidCallback onRetry;
  final VoidCallback onReset;
  final VoidCallback onShowPrivacy;

  @override
  Widget build(BuildContext context) {
    final message = switch (state) {
      SudokuState(unreadableSave: true) =>
        'Saved progress could not be opened.',
      SudokuState(storageError: true) =>
        'Your game could not be read or saved.',
      SudokuState(replacingPuzzle: true) => 'Starting your new puzzle…',
      _ => 'Loading your puzzle…',
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 416),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(message, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 12),
              if (state.storageError)
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              if (state.unreadableSave)
                TextButton(
                  onPressed: onReset,
                  child: const Text('Discard saved progress?'),
                ),
              TextButton(
                onPressed: onShowPrivacy,
                child: const Text('Privacy policy'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _buttonShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
);

final class _DifficultyButton extends StatelessWidget {
  const _DifficultyButton({required this.difficulty, required this.onPressed});

  final SudokuDifficulty difficulty;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 52),
        alignment: AlignmentDirectional.centerStart,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: _buttonShape,
      ),
      onPressed: onPressed,
      child: Row(
        children: [
          Expanded(
            child: Text(
              difficultyLabel(difficulty),
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var bar = 0; bar < 3; bar++)
                Container(
                  width: 5,
                  height: (bar + 2) * 4,
                  margin: const EdgeInsetsDirectional.only(start: 2),
                  decoration: BoxDecoration(
                    color: bar <= difficulty.index
                        ? colors.primary
                        : colors.outlineVariant,
                    borderRadius: const BorderRadius.all(Radius.circular(2)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _EntryBoardArt extends StatelessWidget {
  const _EntryBoardArt({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.secondaryContainer, colors.primaryContainer],
          ),
        ),
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: _EntryBoardPainter(colors),
        ),
      ),
    );
  }
}

final class _EntryBoardPainter extends CustomPainter {
  const _EntryBoardPainter(this.colors);

  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = colors.primary.withValues(alpha: 0.16);
    canvas.drawCircle(Offset(size.width, 0), size.height * 0.85, paint);
    canvas.drawCircle(Offset(0, size.height), size.height * 0.58, paint);

    final side = math.min(size.width, size.height) * 0.72;
    final board = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    final cell = side / 9;
    canvas.drawRRect(
      RRect.fromRectAndRadius(board.inflate(5), const Radius.circular(8)),
      paint..color = colors.surface,
    );

    for (final (column, row) in const [
      (0, 2),
      (1, 0),
      (2, 5),
      (3, 7),
      (4, 4),
      (6, 1),
      (7, 6),
      (8, 3),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH(
          board.left + column * cell,
          board.top + row * cell,
          cell,
          cell,
        ),
        paint..color = column == 4 ? colors.primary : colors.primaryContainer,
      );
    }

    for (var i = 0; i <= 9; i++) {
      final strong = i % 3 == 0;
      paint
        ..color = strong ? colors.primary : colors.outlineVariant
        ..strokeWidth = strong ? 1.2 : 0.55;
      final x = board.left + i * cell;
      final y = board.top + i * cell;
      canvas.drawLine(Offset(x, board.top), Offset(x, board.bottom), paint);
      canvas.drawLine(Offset(board.left, y), Offset(board.right, y), paint);
    }
  }

  @override
  bool shouldRepaint(_EntryBoardPainter oldDelegate) =>
      colors != oldDelegate.colors;
}

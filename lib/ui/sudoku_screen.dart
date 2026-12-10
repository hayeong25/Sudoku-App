import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/sudoku_game.dart';

class SudokuScreen extends StatelessWidget {
  const SudokuScreen({
    required this.state,
    required this.controller,
    required this.onChooseDifficulty,
    required this.onShowPrivacy,
    required this.onBack,
    super.key,
  });

  final SudokuState state;
  final GameController controller;
  final VoidCallback onChooseDifficulty;
  final VoidCallback onShowPrivacy;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final game = state.game;
    if (game == null) return const SizedBox.shrink();

    final selected = state.selectedCell;
    final conflicts = game.conflicts;
    final complete = !game.values.contains(0) && conflicts.isEmpty;
    final notes = selected == null ? 0 : game.notes[selected];
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 24) return const SizedBox.shrink();
        final wide = constraints.maxWidth >= 560;
        final contentWidth = math.min(constraints.maxWidth - 24, 760.0);
        final keysWidth = wide
            ? math.min(contentWidth * .36, 250.0)
            : contentWidth;
        final boardWidth = wide
            ? math.min(
                math.min(contentWidth - keysWidth - 16, 470.0),
                math.max(144.0, constraints.maxHeight - 84),
              )
            : math.min(contentWidth, 470.0);
        final board = SizedBox(
          width: boardWidth,
          height: boardWidth,
          child: _Board(
            game: game,
            selected: selected,
            conflicts: conflicts,
            complete: complete,
            onSelect: (cell) => controller.select(cell, state.session),
            onDigit: (digit) => controller.digit(digit, state.session),
            onErase: () => controller.erase(state.session),
          ),
        );
        final editable =
            selected != null && game.givens[selected] == 0 && !complete;
        final keys = SizedBox(
          width: keysWidth,
          child: _Keypad(
            wide: wide,
            noteMode: state.noteMode,
            canEnter:
                editable && (!state.noteMode || game.values[selected] == 0),
            canErase: editable && (game.values[selected] != 0 || notes != 0),
            canUndo: game.history.isNotEmpty,
            onDigit: (digit) => controller.digit(digit, state.session),
            onNotes: () => controller.toggleNotes(state.session),
            onErase: () => controller.erase(state.session),
            onUndo: () => controller.undo(state.session),
          ),
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Center(
            child: SizedBox(
              width: contentWidth,
              child: Column(
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back),
                      ),
                      OutlinedButton(
                        onPressed: onChooseDifficulty,
                        child: const Text('Difficulty'),
                      ),
                      TextButton(
                        onPressed: onShowPrivacy,
                        child: const Text('Privacy policy'),
                      ),
                    ],
                  ),
                  if (complete || conflicts.isNotEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        complete
                            ? 'Puzzle complete'
                            : 'Underlined numbers repeat',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: complete
                              ? colors.onSurfaceVariant
                              : colors.error,
                        ),
                      ),
                    ),
                  if (notes != 0)
                    Text('notes ${_noteDigits(notes).join(', ')}'),
                  if (game.historyWasDamaged)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Your puzzle was restored. Undo history was cleared '
                        'because it could not be verified.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      board,
                      SizedBox(width: wide ? 16 : 0, height: wide ? 0 : 8),
                      keys,
                    ],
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

class _Board extends StatefulWidget {
  const _Board({
    required this.game,
    required this.selected,
    required this.conflicts,
    required this.complete,
    required this.onSelect,
    required this.onDigit,
    required this.onErase,
  });

  final SudokuGame game;
  final int? selected;
  final Set<int> conflicts;
  final bool complete;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onDigit;
  final VoidCallback onErase;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  final _focus = List.generate(81, (index) => FocusNode());

  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _handleKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final neighbor = switch (key) {
      LogicalKeyboardKey.arrowLeft when index % 9 > 0 => index - 1,
      LogicalKeyboardKey.arrowRight when index % 9 < 8 => index + 1,
      LogicalKeyboardKey.arrowUp when index >= 9 => index - 9,
      LogicalKeyboardKey.arrowDown when index < 72 => index + 9,
      _ => null,
    };
    if (neighbor != null) {
      _focus[neighbor].requestFocus();
      return KeyEventResult.handled;
    }
    final digit = _digitKeys[key];
    final erase =
        key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete;
    if (digit == null && !erase) return KeyEventResult.ignored;
    if (widget.game.givens[index] == 0 && !widget.complete) {
      widget.onSelect(index);
      if (digit != null) {
        widget.onDigit(digit);
      } else {
        widget.onErase();
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: CustomPaint(
          foregroundPainter: _GridPainter(
            colors.outline,
            colors.onSurfaceVariant,
          ),
          child: Column(
            children: [
              for (var row = 0; row < 9; row++)
                Expanded(
                  child: Row(
                    children: [
                      for (var column = 0; column < 9; column++)
                        Expanded(child: _cell(row * 9 + column, colors)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(int index, ColorScheme colors) {
    final value = widget.game.values[index];
    final given = widget.game.givens[index] != 0;
    final notes = widget.game.notes[index];
    final selected = widget.selected == index;
    final conflict = widget.conflicts.contains(index);
    final current = widget.selected;
    final related =
        current != null &&
        (current ~/ 9 == index ~/ 9 || current % 9 == index % 9);
    final description = switch ((given, value, notes)) {
      (true, _, _) => 'given $value',
      (_, > 0, _) => '$value',
      (_, _, > 0) => 'notes ${_noteDigits(notes).join(', ')}',
      _ => 'blank',
    };
    final background = conflict
        ? colors.errorContainer
        : selected
        ? colors.primaryContainer
        : related
        ? colors.surfaceContainerHighest
        : colors.surface;
    final foreground = conflict
        ? colors.onErrorContainer
        : given
        ? colors.onSurface
        : selected
        ? colors.onPrimaryContainer
        : colors.primary;

    void select() {
      widget.onSelect(index);
      _focus[index].requestFocus();
    }

    return Focus(
      focusNode: _focus[index],
      includeSemantics: false,
      onFocusChange: (focused) {
        if (focused) widget.onSelect(index);
      },
      onKeyEvent: (_, event) => _handleKey(index, event),
      child: Semantics(
        key: ValueKey('cell-$index'),
        container: true,
        excludeSemantics: true,
        button: true,
        selected: selected,
        label:
            'Row ${index ~/ 9 + 1}, column ${index % 9 + 1}, $description'
            '${conflict ? ', conflicting number' : ''}',
        onTap: select,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: select,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              border: selected
                  ? Border.all(
                      color: conflict ? colors.error : colors.primary,
                      width: 2,
                    )
                  : null,
            ),
            child: LayoutBuilder(
              builder: (context, limits) {
                final side = math.min(limits.maxHeight, limits.maxWidth);
                final scaler = MediaQuery.textScalerOf(context);
                final size = scaler
                    .scale(side * .57)
                    .clamp(side * .48, side * .72);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (value != 0)
                      Center(
                        child: Text(
                          '$value',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: foreground,
                            fontSize: size.toDouble(),
                            height: 1,
                            fontWeight: given
                                ? FontWeight.bold
                                : FontWeight.w500,
                          ),
                        ),
                      )
                    else if (notes != 0)
                      _Candidates(
                        mask: notes,
                        color: foreground,
                        fontSize: scaler
                            .scale(side * .8 / 3)
                            .clamp(side * .75 / 3, side * .98 / 3)
                            .toDouble(),
                      ),
                    if (conflict)
                      Align(
                        alignment: const Alignment(0, .72),
                        child: SizedBox(
                          key: ValueKey('conflict-$index'),
                          width: side * .43,
                          height: 2,
                          child: ColoredBox(color: foreground),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Candidates extends StatelessWidget {
  const _Candidates({
    required this.mask,
    required this.color,
    required this.fontSize,
  });

  final int mask;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var row = 0; row < 3; row++)
        Expanded(
          child: Row(
            children: [
              for (var column = 0; column < 3; column++)
                Expanded(
                  child: Center(
                    child: mask & (1 << (row * 3 + column + 1)) == 0
                        ? null
                        : Text(
                            '${row * 3 + column + 1}',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: color,
                              fontSize: fontSize,
                              height: 1,
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

class _GridPainter extends CustomPainter {
  const _GridPainter(this.line, this.box);

  final Color line;
  final Color box;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint();
    for (var division = 1; division < 9; division++) {
      final separator = division % 3 == 0;
      final x = (division * size.width / 9).roundToDouble();
      final y = (division * size.height / 9).roundToDouble();
      brush
        ..color = separator ? box : line
        ..strokeWidth = separator ? 2 : 1;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), brush);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), brush);
    }
    brush
      ..color = box
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawRect((Offset.zero & size).deflate(1), brush);
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      oldDelegate.line != line || oldDelegate.box != box;
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.wide,
    required this.noteMode,
    required this.canEnter,
    required this.canErase,
    required this.canUndo,
    required this.onDigit,
    required this.onNotes,
    required this.onErase,
    required this.onUndo,
  });

  final bool wide;
  final bool noteMode;
  final bool canEnter;
  final bool canErase;
  final bool canUndo;
  final ValueChanged<int> onDigit;
  final VoidCallback onNotes;
  final VoidCallback onErase;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = wide || constraints.maxWidth < 270 ? 3 : 5;
      final keyWidth = ((constraints.maxWidth - (columns - 1) * 4) / columns)
          .floorToDouble();
      final scale = MediaQuery.textScalerOf(context);
      final textSize = math.min(18.0, keyWidth / 2.5);

      return Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var digit = 1; digit <= 9; digit++)
                SizedBox(
                  width: keyWidth,
                  child: FilledButton.tonal(
                    key: ValueKey('digit-$digit'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(vertical: 5),
                    ),
                    onPressed: canEnter ? () => onDigit(digit) : null,
                    child: Text(
                      '$digit',
                      textScaler: scale.clamp(
                        maxScaleFactor: keyWidth / textSize,
                      ),
                      style: TextStyle(fontSize: textSize),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            children: [
              IconButton(
                key: const ValueKey('notes'),
                tooltip: 'Notes',
                isSelected: noteMode,
                onPressed: onNotes,
                icon: const Icon(Icons.edit_outlined),
                selectedIcon: const Icon(Icons.edit),
              ),
              IconButton(
                key: const ValueKey('erase'),
                tooltip: 'Erase',
                onPressed: canErase ? onErase : null,
                icon: const Icon(Icons.backspace_outlined),
              ),
              IconButton(
                key: const ValueKey('undo'),
                tooltip: 'Undo',
                onPressed: canUndo ? onUndo : null,
                icon: const Icon(Icons.undo),
              ),
            ],
          ),
        ],
      );
    },
  );
}

Iterable<int> _noteDigits(int mask) sync* {
  for (var number = 1; number <= 9; number++) {
    if (mask & (1 << number) != 0) yield number;
  }
}

final _digitKeys = {
  LogicalKeyboardKey.digit1: 1,
  LogicalKeyboardKey.digit2: 2,
  LogicalKeyboardKey.digit3: 3,
  LogicalKeyboardKey.digit4: 4,
  LogicalKeyboardKey.digit5: 5,
  LogicalKeyboardKey.digit6: 6,
  LogicalKeyboardKey.digit7: 7,
  LogicalKeyboardKey.digit8: 8,
  LogicalKeyboardKey.digit9: 9,
  LogicalKeyboardKey.numpad1: 1,
  LogicalKeyboardKey.numpad2: 2,
  LogicalKeyboardKey.numpad3: 3,
  LogicalKeyboardKey.numpad4: 4,
  LogicalKeyboardKey.numpad5: 5,
  LogicalKeyboardKey.numpad6: 6,
  LogicalKeyboardKey.numpad7: 7,
  LogicalKeyboardKey.numpad8: 8,
  LogicalKeyboardKey.numpad9: 9,
};

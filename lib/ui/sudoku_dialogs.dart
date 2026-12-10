import 'package:material_ui/material_ui.dart';

import '../game/puzzle_catalog.dart';

String difficultyLabel(SudokuDifficulty difficulty) => switch (difficulty) {
  SudokuDifficulty.easy => 'Easy',
  SudokuDifficulty.medium => 'Normal',
  SudokuDifficulty.hard => 'Hard',
};

Future<SudokuDifficulty?> showDifficultyDialog(
  BuildContext context, {
  Offset? anchorPoint,
}) => showDialog<SudokuDifficulty>(
  context: context,
  anchorPoint: anchorPoint,
  builder: (dialogContext) => AlertDialog(
    scrollable: true,
    title: const Text('Choose a difficulty'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final difficulty in SudokuDifficulty.values)
          TextButton(
            style: TextButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(difficulty),
            child: Text(difficultyLabel(difficulty)),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('Cancel'),
      ),
    ],
  ),
);

Future<bool?> showDiscardDialog(
  BuildContext context, {
  required bool updated,
  Offset? anchorPoint,
}) => _showNewPuzzleConfirmation(
  context,
  title: 'Start a new puzzle?',
  message: updated
      ? 'Your progress changed. Starting a new puzzle will discard your latest progress.'
      : 'Your current puzzle progress will be lost.',
  anchorPoint: anchorPoint,
);

Future<bool?> showResetDialog(BuildContext context, {Offset? anchorPoint}) =>
    _showNewPuzzleConfirmation(
      context,
      title: 'Discard saved progress?',
      message: 'Your current puzzle progress will be lost.',
      anchorPoint: anchorPoint,
    );

Future<bool?> _showNewPuzzleConfirmation(
  BuildContext context, {
  required String title,
  required String message,
  Offset? anchorPoint,
}) => showDialog<bool>(
  context: context,
  anchorPoint: anchorPoint,
  builder: (dialogContext) => AlertDialog(
    scrollable: true,
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialogContext).pop(false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(dialogContext).pop(true),
        child: const Text('Start new puzzle'),
      ),
    ],
  ),
);

Future<void> showPrivacyDialog(
  BuildContext context, {
  Offset? anchorPoint,
}) async {
  final isIos = Theme.of(context).platform == TargetPlatform.iOS;
  final removal = isIos
      ? 'You can remove them by uninstalling the app.'
      : 'You can remove them by clearing the app’s storage in Settings or uninstalling it.';
  final storeName = isIos ? 'The App Store' : 'Google Play';
  final showLicenses = await showDialog<bool>(
    context: context,
    anchorPoint: anchorPoint,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: const Text('Privacy policy'),
      content: Text(
        'This app works offline without an account, ads, or analytics. '
        'It does not collect or send personal data. '
        'Your puzzle progress, notes, and undo history are stored on this device. '
        '$removal $storeName handles purchases separately.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Open source licenses'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  if (showLicenses == true && context.mounted) {
    await showDialog<void>(
      context: context,
      anchorPoint: anchorPoint,
      builder: (dialogContext) => const Dialog.fullscreen(
        child: LicensePage(applicationName: 'Sudoku'),
      ),
    );
  }
}

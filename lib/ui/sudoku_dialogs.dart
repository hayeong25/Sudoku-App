import 'package:material_ui/material_ui.dart';

import '../game/puzzle_catalog.dart';

String difficultyLabel(SudokuDifficulty difficulty) => switch (difficulty) {
  SudokuDifficulty.easy => 'Easy',
  SudokuDifficulty.medium => 'Normal',
  SudokuDifficulty.hard => 'Hard',
};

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
      title: const Text('Privacy Policy'),
      content: Text(
        'This app works offline without an account, ads, or analytics. '
        'It does not collect or send personal data.\n\n'
        'Your puzzle progress, notes, and undo history are stored on this device. '
        '$removal\n\n'
        '$storeName handles purchases separately.',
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

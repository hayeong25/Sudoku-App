import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';

final class StorageScreen extends StatelessWidget {
  const StorageScreen({
    required this.state,
    required this.onRetry,
    required this.onReset,
    required this.onShowPrivacy,
    this.onHome,
    super.key,
  });

  final SudokuState state;
  final VoidCallback onRetry;
  final VoidCallback onReset;
  final VoidCallback onShowPrivacy;
  final VoidCallback? onHome;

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
              if (onHome != null)
                TextButton(onPressed: onHome, child: const Text('Home')),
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

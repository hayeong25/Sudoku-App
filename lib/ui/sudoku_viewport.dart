import 'package:flutter/widgets.dart';

/// The center of the usable pane, in window coordinates for a dialog route.
Offset? sudokuDialogAnchor(BuildContext context) {
  final media = MediaQuery.of(context);
  final screen = Offset.zero & media.size;
  final panes = DisplayFeatureSubScreen.subScreensInBounds(
    screen,
    DisplayFeatureSubScreen.avoidBounds(media),
  );
  Offset? anchor;
  var largestArea = -1.0;

  for (final pane in panes) {
    if (pane == screen) return null;
    final padding = media.removeDisplayFeatures(pane).padding;
    final usable = padding.deflateRect(pane);
    final area = usable.isEmpty ? 0.0 : usable.width * usable.height;
    // Flutter returns left before right and top before bottom.
    if (area > largestArea) {
      largestArea = area;
      anchor = usable.isEmpty ? pane.center : usable.center;
    }
  }
  return anchor;
}

class SudokuViewport extends StatelessWidget {
  const SudokuViewport({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final anchor = sudokuDialogAnchor(context);
    final content = SafeArea(child: child);
    return anchor == null
        ? content
        : DisplayFeatureSubScreen(anchorPoint: anchor, child: content);
  }
}

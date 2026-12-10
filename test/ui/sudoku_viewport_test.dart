import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_offline/ui/sudoku_viewport.dart';

const _screenSize = Size(800, 600);
const _bodyKey = Key('viewport-body');

void main() {
  testWidgets('safe padding is applied once on a regular screen', (
    tester,
  ) async {
    final anchor = await _pumpViewport(
      tester,
      padding: const EdgeInsets.fromLTRB(16, 28, 20, 24),
    );

    expect(anchor, isNull);
    expect(
      tester.getRect(find.byKey(_bodyKey)),
      const Rect.fromLTRB(16, 28, 780, 576),
    );
  });

  testWidgets('a vertical hinge chooses the wider usable pane', (tester) async {
    final anchor = await _pumpViewport(
      tester,
      padding: const EdgeInsets.fromLTRB(36, 20, 0, 24),
      feature: const DisplayFeature(
        bounds: Rect.fromLTRB(400, 0, 420, 600),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.unknown,
      ),
    );

    final pane = tester.getRect(find.byKey(_bodyKey));
    expect(pane, const Rect.fromLTRB(420, 20, 800, 576));
    expect(anchor, pane.center);
  });

  testWidgets(
    'equal panes choose the left and top, including a zero-width fold',
    (tester) async {
      final vertical = await _pumpViewport(
        tester,
        feature: const DisplayFeature(
          bounds: Rect.fromLTRB(400, 0, 400, 600),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      );
      expect(
        tester.getRect(find.byKey(_bodyKey)),
        const Rect.fromLTRB(0, 0, 400, 600),
      );
      expect(vertical, const Offset(200, 300));

      final horizontal = await _pumpViewport(
        tester,
        feature: const DisplayFeature(
          bounds: Rect.fromLTRB(0, 290, 800, 310),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.unknown,
        ),
      );
      expect(
        tester.getRect(find.byKey(_bodyKey)),
        const Rect.fromLTRB(0, 0, 800, 290),
      );
      expect(horizontal, const Offset(400, 145));
    },
  );

  testWidgets(
    'a horizontal hinge chooses the taller pane in window coordinates',
    (tester) async {
      final anchor = await _pumpViewport(
        tester,
        padding: const EdgeInsets.fromLTRB(10, 30, 12, 16),
        feature: const DisplayFeature(
          bounds: Rect.fromLTRB(0, 200, 800, 220),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.unknown,
        ),
      );

      final pane = tester.getRect(find.byKey(_bodyKey));
      expect(pane, const Rect.fromLTRB(10, 220, 788, 584));
      expect(anchor, pane.center);
    },
  );

  testWidgets('a flat fold does not split the screen', (tester) async {
    final anchor = await _pumpViewport(
      tester,
      feature: const DisplayFeature(
        bounds: Rect.fromLTRB(400, 0, 400, 600),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      ),
    );

    expect(tester.getSize(find.byKey(_bodyKey)), _screenSize);
    expect(anchor, isNull);
  });
}

Future<Offset?> _pumpViewport(
  WidgetTester tester, {
  EdgeInsets padding = EdgeInsets.zero,
  DisplayFeature? feature,
}) async {
  Offset? anchor;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: _screenSize,
        padding: padding,
        viewPadding: padding,
        displayFeatures: [if (feature != null) feature],
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (context) {
            anchor = sudokuDialogAnchor(context);
            return const SudokuViewport(
              child: SafeArea(child: SizedBox.expand(key: _bodyKey)),
            );
          },
        ),
      ),
    ),
  );
  return anchor;
}

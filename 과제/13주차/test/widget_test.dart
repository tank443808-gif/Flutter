import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week13_app/main.dart';
import 'package:week13_app/widgets/tetris_board.dart';

void main() {
  testWidgets('renders tetris board and responds to restart and pause', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp());
    expect(find.text('TETRIS'), findsOneWidget);
    expect(find.byType(TetrisBoard), findsOneWidget);

    // Verify stats exist
    expect(find.text('SCORE'), findsWidgets);
    expect(find.text('LEVEL'), findsWidgets);

    // Tap pause button in AppBar
    await tester.tap(find.byTooltip('일시정지'));
    await tester.pump();
    expect(find.text('PAUSED'), findsOneWidget);

    // Tap resume in pause overlay
    await tester.tap(find.text('계속하기'));
    await tester.pump();
    expect(find.text('PAUSED'), findsNothing);

    // Tap restart in AppBar
    await tester.tap(find.byTooltip('다시 시작'));
    await tester.pump();
    expect(find.byType(TetrisBoard), findsOneWidget);
  });

  testWidgets('fits small phone display without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MainApp());
    expect(tester.takeException(), isNull);
  });
}

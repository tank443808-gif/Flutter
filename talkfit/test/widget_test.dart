import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/app_state.dart';
import 'package:talkfit/main.dart';

void main() {
  testWidgets('메인 화면에 연습 카드 3개가 표시된다', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(TalkFitApp(state: AppState()));

    expect(find.text('면접 연습'), findsOneWidget);
    expect(find.text('발표 연습'), findsOneWidget);
    expect(find.text('대화 연습'), findsOneWidget);
  });
}

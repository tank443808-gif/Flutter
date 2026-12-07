import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/app_state.dart';
import 'package:talkfit/main.dart';
import 'package:talkfit/mock_ai.dart';
import 'package:talkfit/screens/result_screen.dart';
import 'package:talkfit/speech/tts_service.dart';

import 'fake_tts.dart';

/// 화면 크기별로 주요 화면이 넘침(overflow) 없이 그려지는지 확인
void main() {
  setUp(() => TtsService.instance = FakeTts());

  for (final size in const [Size(360, 740), Size(1280, 800)]) {
    testWidgets('모든 탭 레이아웃 ${size.width.toInt()}px', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final state = AppState()..login(provider: 'Google');
      await tester.pumpWidget(TalkFitApp(state: state));
      for (var i = 0; i < 4; i++) {
        state.tab = i;
        await tester.pumpAndSettle();
      }

      // 결과 화면
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.push(MaterialPageRoute(builder: (_) => ResultScreen(record: MockAi.demoRecords().first)));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pumpAndSettle();

      // 로그아웃 상태(비회원) 화면
      state.logout();
      for (var i = 0; i < 4; i++) {
        state.tab = i;
        await tester.pumpAndSettle();
      }
    });
  }
}

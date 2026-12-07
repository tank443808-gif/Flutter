import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/app_state.dart';
import 'package:talkfit/main.dart';
import 'package:talkfit/screens/login_screen.dart';
import 'package:talkfit/speech/tts_service.dart';
import 'package:talkfit/widgets/logo.dart';

import 'fake_tts.dart';

void main() {
  setUp(() => TtsService.instance = FakeTts());

  Future<AppState> pumpApp(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = AppState();
    await tester.pumpWidget(TalkFitApp(state: state));
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets('설정 탭에서 로고를 누르면 홈으로', (tester) async {
    final state = await pumpApp(tester, const Size(400, 860));
    state.tab = 3;
    await tester.pumpAndSettle();

    // 설정 화면 맨 아래 로고까지 스크롤
    await tester.drag(find.text('음성 원본 저장 동의'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(HomeLogoButton).last);
    await tester.pumpAndSettle();
    expect(state.tab, 0);
  });

  testWidgets('로그인 화면에서 로고를 누르면 화면을 닫고 홈으로', (tester) async {
    final state = await pumpApp(tester, const Size(400, 860));
    state.tab = 2;
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.byType(HomeLogoButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);
    expect(state.tab, 0);
  });

  testWidgets('PC 사이드 메뉴 로고를 누르면 홈으로', (tester) async {
    final state = await pumpApp(tester, const Size(1280, 860));
    state.tab = 1;
    await tester.pumpAndSettle();

    await tester.tap(find.byType(HomeLogoButton).first);
    await tester.pumpAndSettle();
    expect(state.tab, 0);
  });
}

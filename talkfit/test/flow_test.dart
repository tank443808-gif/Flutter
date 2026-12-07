import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/app_state.dart';
import 'package:talkfit/main.dart';
import 'package:talkfit/speech/speech_service.dart';
import 'package:talkfit/speech/tts_service.dart';

import 'fake_speech.dart';
import 'fake_tts.dart';

void main() {
  setUp(() {
    SpeechService.instance = FakeSpeech();
    TtsService.instance = FakeTts();
  });

  testWidgets('비회원 연습 → 결과 → 로그인 저장 → 기록/성장 분석', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = AppState();
    await tester.pumpWidget(TalkFitApp(state: state));

    // 면접 → 빠른 연습
    await tester.tap(find.text('면접 연습'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('바로 시작'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('질문을 준비하고 있어요…'), findsOneWidget);

    // 질문 생성 + 음성 재생 시뮬레이션 대기
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('답변을 기다리고 있어요'), findsOneWidget);

    // 음성 인식 → 중간 결과 표시 → 사용자가 종료 → 제출
    await tester.tap(find.text('말하기'));
    await tester.pump(); // 마이크 준비
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('인식 종료'), findsOneWidget);
    expect(find.text('저는 캐시를 도입해'), findsOneWidget); // 부분 인식 결과
    await tester.tap(find.text('인식 종료'));
    await tester.pump();
    await tester.tap(find.text('답변 제출'));
    await tester.pump(const Duration(milliseconds: 2500));

    // 텍스트 모드로 두 번째 질문 답변
    await tester.tap(find.text('텍스트'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '저는 팀원과 일정을 다시 조율해 문제를 해결했습니다.');
    await tester.pump();
    await tester.tap(find.text('답변 제출'));
    await tester.pump(const Duration(milliseconds: 2500));

    // 연습 종료 → 분석
    await tester.tap(find.text('연습 종료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('종료하고 분석'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('AI가 답변을 분석하고 있어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('면접 연습 결과'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('로그인 후 저장'), 300);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('비회원 결과는 저장되지 않아요'), findsOneWidget);

    // 로그인 후 저장
    await tester.tap(find.text('로그인 후 저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google로 계속하기'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(state.isLoggedIn, isTrue);
    expect(state.records.length, 7); // 데모 6 + 방금 결과 1

    // 기록 화면으로 이동 후 개별 삭제
    await tester.scrollUntilVisible(find.text('연습 기록으로'), 200);
    await tester.tap(find.text('연습 기록으로'));
    await tester.pumpAndSettle();
    expect(state.tab, 1);
    await tester.tap(find.byTooltip('삭제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(state.records.length, 6);

    // 성장 분석 탭
    state.tab = 2;
    await tester.pumpAndSettle();
    expect(find.text('날짜별 종합 점수'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/ai/ai_coach.dart';
import 'package:talkfit/models.dart';
import 'package:talkfit/practice_controller.dart';
import 'package:talkfit/speech/speech_service.dart';

import 'fake_speech.dart';
import 'fake_tts.dart';

/// 즉시 질문을 돌려주는 코치 (음성 흐름만 확인하기 위해)
class _InstantCoach extends MockCoach {
  @override
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index) async => '질문 ${index + 1}';
}

Future<PracticeController> _ready(SpeechService speech, {VoiceInputMode mode = VoiceInputMode.manual}) async {
  final c = PracticeController(
    config: const PracticeConfig(type: PracticeType.interview),
    voiceInputMode: mode,
    coach: _InstantCoach(),
    speech: speech,
    tts: FakeTts(),
  );
  c.start();
  // 질문 생성 + AI 음성 재생 대기(1.4초)
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  return c;
}

void main() {
  test('인식 결과가 입력창에 이어 붙고, 끝나면 답변 대기 상태로 돌아온다', () async {
    final c = await _ready(FakeSpeech(sentence: '안녕하세요 지원자입니다'));
    addTearDown(c.dispose);
    expect(c.phase, ChatPhase.waiting);

    c.input.text = '먼저';
    await c.startListening();
    expect(c.phase, ChatPhase.listening);
    await Future<void>.delayed(const Duration(milliseconds: 350));

    expect(c.input.text, '먼저 안녕하세요 지원자입니다');
    expect(c.phase, ChatPhase.waiting);
    expect(c.usedVoice, isTrue);
  });

  test('취소하면 이번에 인식한 내용만 버린다', () async {
    final c = await _ready(FakeSpeech(sentence: '하나 둘 셋 넷 다섯'));
    addTearDown(c.dispose);
    c.input.text = '기존';
    await c.startListening();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    c.cancelListening();
    expect(c.input.text, '기존');
    expect(c.phase, ChatPhase.waiting);
  });

  test('마이크 권한이 없으면 안내하고 텍스트 입력으로 전환한다', () async {
    final c = await _ready(
      FakeSpeech(startFailure: const SpeechFailure(SpeechFailureKind.permission, '마이크 권한이 필요해요.')),
    );
    addTearDown(c.dispose);
    await c.startListening();
    await Future<void>.delayed(Duration.zero);

    expect(c.speechNotice, '마이크 권한이 필요해요.');
    expect(c.inputMode, InputMode.text);
    expect(c.phase, ChatPhase.waiting);
  });

  test('음성 인식을 지원하지 않는 환경이면 시작하지 않고 텍스트로 전환한다', () async {
    final speech = FakeSpeech(readyFailure: const SpeechFailure(SpeechFailureKind.unavailable, '지원하지 않아요'));
    final c = await _ready(speech);
    addTearDown(c.dispose);
    await c.startListening();

    expect(speech.startCount, 0);
    expect(c.inputMode, InputMode.text);
    expect(c.speechNotice, '지원하지 않아요');
  });

  test('인식이 안 됐을 때는 음성 모드를 유지한다', () async {
    final c = await _ready(FakeSpeech(startFailure: const SpeechFailure(SpeechFailureKind.noSpeech, '음성이 인식되지 않았어요.')));
    addTearDown(c.dispose);
    await c.startListening();
    await Future<void>.delayed(Duration.zero);

    expect(c.inputMode, InputMode.voice);
    expect(c.speechNotice, isNotNull);
  });

  test('자동 입력 모드면 질문이 끝난 뒤 자동으로 듣기 시작한다', () async {
    final speech = FakeSpeech();
    final c = await _ready(speech, mode: VoiceInputMode.auto);
    addTearDown(c.dispose);
    expect(speech.startCount, 1);
  });
}

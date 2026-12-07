import 'package:flutter_test/flutter_test.dart';

import 'package:talkfit/ai/ai_coach.dart';
import 'package:talkfit/models.dart';
import 'package:talkfit/practice_controller.dart';

import 'fake_speech.dart';
import 'fake_tts.dart';

class _InstantCoach extends MockCoach {
  @override
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index) async => '질문 ${index + 1}';
}

PracticeController _controller(
  FakeTts tts, {
  bool voiceOutput = true,
  VoiceInputMode mode = VoiceInputMode.manual,
  FakeSpeech? speech,
}) => PracticeController(
  config: const PracticeConfig(type: PracticeType.interview),
  voiceInputMode: mode,
  coach: _InstantCoach(),
  speech: speech ?? FakeSpeech(),
  tts: tts,
  voiceOutput: voiceOutput,
);

void main() {
  test('질문을 음성으로 읽고, 다 읽은 뒤 답변 대기로 바뀐다', () async {
    final tts = FakeTts(duration: const Duration(milliseconds: 200));
    final c = _controller(tts);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(tts.spoken, ['질문 1']);
    expect(c.phase, ChatPhase.aiSpeaking);

    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(c.phase, ChatPhase.waiting);
  });

  test('음성 건너뛰기를 누르면 바로 답변할 수 있다', () async {
    final tts = FakeTts(duration: const Duration(seconds: 10));
    final c = _controller(tts);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    c.skipSpeaking();
    await Future<void>.delayed(Duration.zero);
    expect(c.phase, ChatPhase.waiting);
  });

  test('AI 음성을 끄면 읽지 않고 바로 답변 대기', () async {
    final tts = FakeTts();
    final c = _controller(tts, voiceOutput: false);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(tts.spoken, isEmpty);
    expect(c.phase, ChatPhase.waiting);
  });

  test('질문 다시 듣기', () async {
    final tts = FakeTts(duration: const Duration(milliseconds: 100));
    final c = _controller(tts);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(c.phase, ChatPhase.waiting);

    final replay = c.replayQuestion();
    expect(c.phase, ChatPhase.aiSpeaking);
    await replay;
    expect(tts.spoken, ['질문 1', '질문 1']);
    expect(c.phase, ChatPhase.waiting);
  });

  test('자동 입력 모드는 AI가 다 읽은 뒤에 듣기 시작한다 (AI 목소리 녹음 방지)', () async {
    final tts = FakeTts(duration: const Duration(milliseconds: 300));
    final speech = FakeSpeech();
    final c = _controller(tts, mode: VoiceInputMode.auto, speech: speech);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(speech.startCount, 0); // 아직 읽는 중
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(speech.startCount, 1);
  });

  test('읽는 도중 연습을 종료하면 음성을 멈춘다', () async {
    final tts = FakeTts(duration: const Duration(seconds: 10));
    final c = _controller(tts);
    addTearDown(c.dispose);

    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final done = c.finish();
    expect(c.phase, ChatPhase.analyzing);
    await done;
    expect(c.phase, ChatPhase.done);
  });
}

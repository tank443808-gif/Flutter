import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:talkfit/ai/ai_coach.dart';
import 'package:talkfit/ai/claude_client.dart';
import 'package:talkfit/ai/claude_coach.dart';
import 'package:talkfit/models.dart';
import 'package:talkfit/practice_controller.dart';

import 'fake_speech.dart';
import 'fake_tts.dart';

/// Claude 응답 형태를 흉내 낸다 (thinking 블록 + JSON text 블록)
http.Response _ok(Map<String, dynamic> json, {String stop = 'end_turn'}) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'stop_reason': stop,
      'content': [
        {'type': 'thinking', 'thinking': ''},
        {'type': 'text', 'text': jsonEncode(json)},
      ],
    }),
  ),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _config = PracticeConfig(
  type: PracticeType.interview,
  topic: '백엔드 개발자',
  situation: '신입 공채 1차 실무 면접',
  difficulty: Difficulty.hard,
  questionCount: 3,
  inputMode: InputMode.text,
);

void main() {
  group('질문 생성', () {
    test('연습 설정과 이전 대화가 요청에 들어간다', () async {
      late Map<String, dynamic> sent;
      late Map<String, String> headers;
      final coach = ClaudeCoach(
        ClaudeClient(
          'test-key',
          httpClient: MockClient((req) async {
            sent = jsonDecode(req.body) as Map<String, dynamic>;
            headers = req.headers;
            return _ok({'question': '캐시를 도입한 근거를 수치로 설명해 주세요.', 'is_follow_up': true});
          }),
        ),
      );

      final q = await coach.nextQuestion(_config, [('자기소개 부탁드립니다.', '저는 캐시로 속도를 개선했습니다.')], 1);

      expect(q, '캐시를 도입한 근거를 수치로 설명해 주세요.');
      expect(sent['model'], 'claude-opus-5-5');
      expect(headers['x-api-key'], 'test-key');
      final user = (sent['messages'] as List).first['content'] as String;
      expect(user, contains('백엔드 개발자'));
      expect(user, contains('신입 공채 1차 실무 면접'));
      expect(user, contains('난이도: 어려움'));
      expect(user, contains('질문 2/3'));
      expect(user, contains('저는 캐시로 속도를 개선했습니다.'));
      expect(sent['system'] as String, contains('면접관'));
      expect((sent['output_config'] as Map)['format'], isNotNull);
    });

    test('HTTP 오류는 사용자용 메시지로 바뀐다', () async {
      final coach = ClaudeCoach(
        ClaudeClient(
          'bad',
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': {'message': 'invalid x-api-key'},
              }),
              401,
            ),
          ),
        ),
      );
      expect(
        () => coach.nextQuestion(_config, const [], 0),
        throwsA(isA<AiException>().having((e) => e.message, 'message', contains('API 키'))),
      );
    });

    test('refusal 은 오류로 처리한다', () async {
      final coach = ClaudeCoach(ClaudeClient('k', httpClient: MockClient((_) async => _ok({}, stop: 'refusal'))));
      expect(() => coach.nextQuestion(_config, const [], 0), throwsA(isA<AiException>()));
    });
  });

  test('답변별 분석을 모아 기록을 만들고, 종합 점수는 평가 가능한 항목의 평균이다', () async {
    var reviewCalls = 0;
    final coach = ClaudeCoach(
      ClaudeClient(
        'k',
        httpClient: MockClient((req) async {
          final body = jsonDecode(req.body) as Map;
          final required = (((body['output_config'] as Map)['format'] as Map)['schema'] as Map)['required'] as List;
          if (required.contains('improved_answer')) {
            reviewCalls++;
            return _ok({
              'score': 75,
              'strength': '수치로 성과를 설명함',
              'problem': '근거 부족',
              'improved_answer': '개선',
              'reason': '이유',
              'metrics': [
                {'metric': 'clarity', 'evaluable': true, 'score': 80, 'evidence': '결론을 먼저 말함'},
                {'metric': 'specificity', 'evaluable': true, 'score': 60, 'evidence': '수치 없음'},
                {'metric': 'logic', 'evaluable': true, 'score': 70, 'evidence': ''},
                {'metric': 'delivery', 'evaluable': true, 'score': 90, 'evidence': ''},
                {'metric': 'creativity', 'evaluable': false, 'score': 0, 'evidence': ''},
                {'metric': 'relevance', 'evaluable': true, 'score': 100, 'evidence': ''},
              ],
            });
          }
          return _ok({
            'summary': '핵심은 분명하지만 근거가 부족합니다.',
            'strengths': ['결론을 먼저 말함'],
            'weaknesses': ['수치 근거 부족'],
            'first_to_improve': '구체성: 성과를 수치로 말하세요.',
          });
        }),
      ),
    );

    final r = await coach.evaluate(
      config: _config,
      qa: const [('질문1', '저는 캐시를 도입해 응답 시간을 40퍼센트 줄인 경험이 있습니다.'), ('질문2', null)],
      startedAt: DateTime(2026, 12, 1),
      usedVoice: false,
    );

    expect(reviewCalls, 1); // 건너뛴 질문은 AI 를 부르지 않음
    expect(r.evaluatedByAi, isTrue);
    expect(r.metricScores[Metric.creativity], isNull); // 평가 불가
    expect(r.overall, 80); // (80+60+70+90+100)/5
    expect(r.lowConfidence, containsAll([Metric.delivery, Metric.creativity]));
    expect(r.metricEvidence[Metric.clarity], '결론을 먼저 말함');
    expect(r.summary, '핵심은 분명하지만 근거가 부족합니다.');
    expect(r.feedbacks, hasLength(2));
    expect(r.feedbacks[0].score, 75);
    expect(r.feedbacks[1].skipped, isTrue);
  });

  test('미리 끝난 답변 분석은 다시 요청하지 않고, 요약이 실패하면 점수 기반 요약을 쓴다', () async {
    var calls = 0;
    final coach = ClaudeCoach(
      ClaudeClient(
        'k',
        httpClient: MockClient((_) async {
          calls++;
          return http.Response('{"error":{"message":"boom"}}', 500);
        }),
      ),
    );
    final early = Future.value(
      const AnswerReview(
        score: 70,
        strength: '좋음',
        problem: '결론이 늦음',
        improvedAnswer: '개선',
        reason: '이유',
        metricScores: {Metric.clarity: 70, Metric.logic: 60},
      ),
    );
    final r = await coach.evaluate(
      config: _config,
      qa: const [('질문1', '저는 캐시를 도입해 응답 시간을 40퍼센트 줄인 경험이 있습니다.')],
      startedAt: DateTime(2026, 12, 1),
      usedVoice: true,
      pending: [early],
    );
    expect(calls, 1); // 요약 요청 1번뿐 (답변 분석은 미리 끝남)
    expect(r.overall, 65);
    expect(r.feedbacks.single.problem, '결론이 늦음');
    expect(r.summary, isNotEmpty); // 점수 기반 요약
    expect(r.firstToImprove, '결론이 늦음');
  });

  test('질문 생성에 실패하면 오류 상태가 되고 다시 시도할 수 있다', () async {
    var calls = 0;
    final coach = ClaudeCoach(
      ClaudeClient(
        'k',
        httpClient: MockClient((_) async {
          calls++;
          if (calls == 1) throw http.ClientException('offline');
          return _ok({'question': '자기소개 부탁드립니다.', 'is_follow_up': false});
        }),
      ),
    );
    final c = PracticeController(
      config: _config,
      voiceInputMode: VoiceInputMode.manual,
      coach: coach,
      speech: FakeSpeech(),
      tts: FakeTts(),
    );
    addTearDown(c.dispose);

    c.start();
    await pumpEventQueue();
    expect(c.phase, ChatPhase.error);
    expect(c.errorStage, ErrorStage.question);
    expect(c.errorMessage, contains('네트워크'));

    c.retry();
    await pumpEventQueue();
    expect(c.messages.single.text, '자기소개 부탁드립니다.');
    expect(c.phase, ChatPhase.aiSpeaking);
  });

  test('API 키가 없으면 데모 코치를 쓴다', () {
    expect(AiCoach.create().isLive, isFalse);
  });
}

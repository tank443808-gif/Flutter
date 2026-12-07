import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:talkfit/ai/claude_client.dart' show AiException;
import 'package:talkfit/ai/claude_coach.dart';
import 'package:talkfit/ai/gemini_client.dart';
import 'package:talkfit/mock_ai.dart';
import 'package:talkfit/models.dart';

/// Interactions API 응답 흉내: 생각(thought) 단계 + 결과(model_output) 단계
http.Response _ok(Map<String, dynamic> json, {String status = 'completed'}) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'status': status,
      'steps': [
        {'type': 'thought', 'signature': 'abc', 'summary': '생각 요약'},
        {
          'type': 'model_output',
          'content': [
            {'type': 'text', 'text': jsonEncode(json)},
          ],
        },
      ],
    }),
  ),
  200,
);

void main() {
  test('요청 형식: 모델·키 헤더·시스템 지시·JSON 스키마', () async {
    late http.Request req;
    final client = GeminiClient(
      'g-key',
      httpClient: MockClient((r) async {
        req = r;
        return _ok({'question': '자기소개 부탁드립니다.', 'is_follow_up': false});
      }),
    );
    final coach = ClaudeCoach(client);
    final q = await coach.nextQuestion(
      const PracticeConfig(type: PracticeType.interview, topic: '백엔드 개발자'),
      const [],
      0,
    );

    expect(q, '자기소개 부탁드립니다.');
    expect(req.url.toString(), 'https://generativelanguage.googleapis.com/v1beta/interactions');
    expect(req.headers['x-goog-api-key'], 'g-key');
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    expect(body['model'], 'gemini-3.5-flash-lite'); // 질문은 빠른 모델
    expect(body['system_instruction'] as String, contains('면접관'));
    expect(body['input'] as String, contains('백엔드 개발자'));
    expect((body['response_format'] as Map)['mime_type'], 'application/json');
    expect((body['generation_config'] as Map)['thinking_level'], 'minimal');
    expect(coach.label, contains('gemini-3.6-flash'));
  });

  test('서버 과부하(503)면 다시 시도하고, 계속되면 다른 모델로 바꾼다', () async {
    final models = <String>[];
    final client = GeminiClient(
      'k',
      httpClient: MockClient((r) async {
        final m = (jsonDecode(r.body) as Map)['model'] as String;
        models.add(m);
        if (m == GeminiClient.defaultFastModel) {
          return http.Response('{"error":{"message":"high demand","code":"service_unavailable"}}', 503);
        }
        return _ok({'question': '대체 모델 질문'});
      }),
    )..retryDelay = Duration.zero;

    final json = await client.createJson(system: 's', user: 'u', schema: const {}, effort: 'low');
    expect(json['question'], '대체 모델 질문');
    expect(models, [GeminiClient.defaultFastModel, GeminiClient.defaultFastModel, GeminiClient.defaultModel]);
  });

  test('분당 한도(429)면 안내된 시간만큼 기다렸다 같은 모델로, 하루 한도면 다른 모델로', () async {
    expect(GeminiClient.parseRetryAfter('Please retry in 29s or upgrade'), const Duration(seconds: 30));
    expect(
      GeminiClient.parseRetryAfter('Please retry in 16h34m37s or'),
      const Duration(hours: 16, minutes: 34, seconds: 38),
    );
    expect(GeminiClient.parseRetryAfter('no hint'), isNull);

    // 분당 한도 → 같은 모델로 다시
    var models = <String>[];
    var first = true;
    var client = GeminiClient(
      'k',
      httpClient: MockClient((r) async {
        models.add((jsonDecode(r.body) as Map)['model'] as String);
        if (first) {
          first = false;
          return http.Response(
            '{"error":{"message":"Rate limit exceeded (limit: 15 requests per minute). Please retry in 0s"}}',
            429,
          );
        }
        return _ok({'ok': true});
      }),
    )..retryDelay = Duration.zero;
    await client.createJson(system: 's', user: 'u', schema: const {}, effort: 'medium');
    expect(models, [GeminiClient.defaultFastModel, GeminiClient.defaultFastModel]);

    // 하루 한도 → 기다리지 않고 바로 다른 모델
    models = [];
    first = true;
    client = GeminiClient(
      'k',
      httpClient: MockClient((r) async {
        models.add((jsonDecode(r.body) as Map)['model'] as String);
        if (first) {
          first = false;
          return http.Response('{"error":{"message":"(limit: 20 requests per day). Please retry in 16h34m37s"}}', 429);
        }
        return _ok({'ok': true});
      }),
    )..retryDelay = Duration.zero;
    await client.createJson(system: 's', user: 'u', schema: const {}, effort: 'medium');
    expect(models, [GeminiClient.defaultFastModel, GeminiClient.defaultModel]);
  });

  test('생각(thought) 단계는 무시하고 결과 텍스트만 읽는다', () {
    expect(
      GeminiClient.extractText({
        'steps': [
          {'type': 'thought', 'summary': '무시'},
          {
            'type': 'model_output',
            'content': [
              {'type': 'text', 'text': '{"a":'},
              {'type': 'text', 'text': '1}'},
            ],
          },
        ],
      }),
      '{"a":1}',
    );
  });

  test('오류: 무료 사용량 초과(429)와 응답 끊김', () async {
    final limited = GeminiClient('k', httpClient: MockClient((_) async => http.Response('{"error":{}}', 429)));
    expect(
      () => limited.createJson(system: 's', user: 'u', schema: const {}),
      throwsA(isA<AiException>().having((e) => e.message, 'm', contains('무료 사용량'))),
    );
    // 실제로 받은 응답: 프로젝트에 무료 구간이 막혀 있을 때
    final noFree = GeminiClient(
      'k',
      httpClient: MockClient(
        (_) async => http.Response(
          '{"error":{"message":"The Gemini API free tier is not available for this project.","code":"permission_denied"}}',
          403,
        ),
      ),
    );
    expect(
      () => noFree.createJson(system: 's', user: 'u', schema: const {}),
      throwsA(isA<AiException>().having((e) => e.message, 'm', contains('무료 사용이 막혀'))),
    );
    final cut = GeminiClient('k', httpClient: MockClient((_) async => _ok({}, status: 'incomplete')));
    expect(
      () => cut.createJson(system: 's', user: 'u', schema: const {}),
      throwsA(isA<AiException>().having((e) => e.message, 'm', contains('끊겼'))),
    );
  });

  test('AI 성장 분석: 누적 기록을 보내고 결과를 해석한다', () async {
    late String sentUser;
    final coach = ClaudeCoach(
      GeminiClient(
        'k',
        httpClient: MockClient((r) async {
          sentUser = (jsonDecode(r.body) as Map)['input'] as String;
          return _ok({
            'summary': '구체성이 꾸준히 올랐어요.',
            'recurring_problems': ['결론이 늦게 나옴'],
            'strengths': ['경험 중심 답변'],
            'recommendations': [
              {'title': '두괄식 연습', 'how': '첫 문장에 결론을 말해 보세요.'},
            ],
            'focus_metric': 'logic',
          });
        }),
      ),
    );
    final records = MockAi.demoRecords();
    final g = await coach.analyzeGrowth(records);

    expect(sentUser, contains('총 ${records.length}회'));
    expect(sentUser, contains('1회차'));
    expect(g.byAi, isTrue);
    expect(g.summary, '구체성이 꾸준히 올랐어요.');
    expect(g.recurringProblems, ['결론이 늦게 나옴']);
    expect(g.recommendations.single.title, '두괄식 연습');
    expect(g.focusMetric, Metric.logic);
  });

  test('AI 없이도 계산으로 성장 분석을 만든다', () {
    final g = MockAi.growthInsight(MockAi.demoRecords());
    expect(g.byAi, isFalse);
    expect(g.summary, contains('회 연습'));
    expect(g.focusMetric, isNotNull);
  });
}

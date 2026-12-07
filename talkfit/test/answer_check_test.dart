import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:talkfit/ai/answer_check.dart';
import 'package:talkfit/ai/claude_client.dart';
import 'package:talkfit/ai/claude_coach.dart';
import 'package:talkfit/mock_ai.dart';
import 'package:talkfit/models.dart';

const _gibberish = 'ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ ㅇ';
const _good = '저의 강점은 꼼꼼함입니다. 팀 프로젝트에서 테스트를 직접 작성해 배포 오류를 절반으로 줄였습니다.';
const _config = PracticeConfig(type: PracticeType.interview);

void main() {
  group('의미 없는 답변 검사', () {
    test('같은 글자 반복·자음만·기호만은 걸러낸다', () {
      expect(AnswerCheck.problem(_gibberish), isNotNull);
      expect(AnswerCheck.problem('ㅋㅋㅋㅋㅋㅋㅋㅋ'), contains('자음'));
      expect(AnswerCheck.problem('아아아아아아아아아아'), contains('반복'));
      expect(AnswerCheck.problem('하하하하하하하하'), contains('반복'));
      expect(AnswerCheck.problem('asdfasdfasdfasdf'), contains('반복'));
      expect(AnswerCheck.problem('...!!!???'), isNotNull);
      expect(AnswerCheck.problem('네'), isNotNull);
    });

    test('정상적인 답변은 통과시킨다', () {
      expect(AnswerCheck.problem(_good), isNull);
      expect(AnswerCheck.problem('잘 모르겠습니다'), isNull);
      expect(AnswerCheck.problem('I worked on a backend API project.'), isNull);
    });
  });

  group('데모 평가', () {
    test('ㅇ만 입력하면 점수를 주지 않고 평가 불가', () {
      final r = MockAi.evaluate(
        config: _config,
        qa: const [('질문1', _gibberish), ('질문2', _gibberish)],
        startedAt: DateTime(2026, 12, 1),
        usedVoice: false,
      );
      expect(r.overall, isNull);
      expect(r.metricScores.values.every((s) => s == null), isTrue);
      expect(r.feedbacks.every((f) => f.score == 0), isTrue);
      expect(r.feedbacks.first.problem, contains('자음'));
      expect(r.summary, contains('의미 있는 내용'));
    });

    test('의미 없는 답변이 섞이면 그 답변은 0점이고 종합 점수도 낮아진다', () {
      final mixed = MockAi.evaluate(
        config: _config,
        qa: const [('질문1', _good), ('질문2', _gibberish)],
        startedAt: DateTime(2026, 12, 1),
        usedVoice: false,
      );
      final good = MockAi.evaluate(
        config: _config,
        qa: const [('질문1', _good), ('질문2', _good)],
        startedAt: DateTime(2026, 12, 1),
        usedVoice: false,
      );
      expect(mixed.feedbacks[1].score, 0);
      expect(mixed.overall!, lessThan(good.overall!));
    });
  });

  group('AI 평가', () {
    test('의미 있는 답변이 없으면 API 를 호출하지 않고 평가 불가', () async {
      var calls = 0;
      final coach = ClaudeCoach(
        ClaudeClient(
          'k',
          httpClient: MockClient((_) async {
            calls++;
            return http.Response('{}', 500);
          }),
        ),
      );
      final r = await coach.evaluate(
        config: _config,
        qa: const [('질문1', _gibberish)],
        startedAt: DateTime(2026, 12, 1),
        usedVoice: false,
      );
      expect(calls, 0);
      expect(r.overall, isNull);
      expect(r.feedbacks.single.score, 0);
    });

    test('의미 없는 답변은 AI 에 보내지 않고 0점, 정상 답변만 AI 가 분석', () async {
      final evaluated = <String>[];
      final coach = ClaudeCoach(
        ClaudeClient(
          'k',
          httpClient: MockClient((req) async {
            final body = jsonDecode(req.body) as Map;
            final user = (body['messages'] as List).first['content'] as String;
            final required = (((body['output_config'] as Map)['format'] as Map)['schema'] as Map)['required'] as List;
            final Map<String, dynamic> out;
            if (required.contains('improved_answer')) {
              evaluated.add(user.split('## 평가할 답변').last);
              out = {
                'score': 70,
                'strength': '좋음',
                'problem': '-',
                'improved_answer': '개선',
                'reason': '이유',
                'metrics': [
                  for (final k in ['clarity', 'specificity', 'logic', 'delivery', 'creativity', 'relevance'])
                    {'metric': k, 'evaluable': true, 'score': 60, 'evidence': ''},
                ],
              };
            } else {
              out = {'summary': '요약', 'strengths': <String>[], 'weaknesses': <String>[], 'first_to_improve': '개선'};
            }
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'stop_reason': 'end_turn',
                  'content': [
                    {'type': 'text', 'text': jsonEncode(out)},
                  ],
                }),
              ),
              200,
            );
          }),
        ),
      );

      final r = await coach.evaluate(
        config: _config,
        qa: const [('질문1', _good), ('질문2', _gibberish)],
        startedAt: DateTime(2026, 12, 1),
        usedVoice: false,
      );
      expect(evaluated, hasLength(1)); // 정상 답변만 AI 분석
      expect(evaluated.single, contains('꼼꼼함'));
      expect(r.feedbacks[0].score, 70);
      expect(r.feedbacks[1].score, 0);
      expect(r.feedbacks[1].strength, '-');
      expect(r.feedbacks[1].problem, contains('자음'));
      // 의미 없는 답변이 섞이면 항목 점수도 내려간다 (60과 0의 평균)
      expect(r.metricScores[Metric.clarity], 30);
    });
  });
}

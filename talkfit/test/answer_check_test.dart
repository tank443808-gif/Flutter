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

    test('의미 없는 답변은 AI 가 점수를 줘도 0점, 대화 기록에 자동 검사 표시', () async {
      late String sentUser;
      final coach = ClaudeCoach(
        ClaudeClient(
          'k',
          httpClient: MockClient((req) async {
            sentUser = ((jsonDecode(req.body) as Map)['messages'] as List).first['content'] as String;
            final body = {
              'summary': '요약',
              'strengths': <String>[],
              'weaknesses': <String>[],
              'first_to_improve': '개선',
              'metrics': [
                for (final k in ['clarity', 'specificity', 'logic', 'delivery', 'creativity', 'relevance'])
                  {'metric': k, 'evaluable': true, 'score': 60, 'low_confidence': false, 'evidence': ''},
              ],
              'answers': [
                {
                  'question_index': 1,
                  'score': 70,
                  'strength': '좋음',
                  'problem': '-',
                  'improved_answer': '개선',
                  'reason': '이유',
                },
                {
                  'question_index': 2,
                  'score': 75,
                  'strength': '경험을 바탕으로 답변을 구성했습니다.',
                  'problem': '-',
                  'improved_answer': '개선',
                  'reason': '이유',
                },
              ],
            };
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'stop_reason': 'end_turn',
                  'content': [
                    {'type': 'text', 'text': jsonEncode(body)},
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
      expect(sentUser, contains('[자동 검사:'));
      expect(r.feedbacks[0].score, 70);
      expect(r.feedbacks[1].score, 0); // AI 가 75점을 줘도 0점
      expect(r.feedbacks[1].strength, '-');
      expect(r.feedbacks[1].problem, contains('자음'));
    });
  });
}

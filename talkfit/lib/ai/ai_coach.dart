import '../mock_ai.dart';
import 'answer_check.dart';
import '../models.dart';
import 'claude_coach.dart';
import 'gemini_client.dart';

/// 질문 1개와 그에 대한 답변 (null = 건너뜀)
typedef QaTurn = (String question, String? answer);

/// 연습 중 AI 역할(면접관·청중·대화 상대)과 최종 평가를 담당한다.
abstract class AiCoach {
  /// 실제 AI 에 연결되어 있는지 (false = 데모 모드)
  bool get isLive;

  /// [history] 를 바탕으로 [index] 번째(0부터) 질문을 만든다.
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index);

  /// 답변 하나([qa] 의 [index] 번째)를 분석한다. 연습 중 답변을 낼 때마다 미리 호출해
  /// 마지막 분석 대기 시간을 줄인다.
  Future<AnswerReview> reviewAnswer(PracticeConfig config, List<QaTurn> qa, int index);

  /// 전체 대화를 분석해 결과를 만든다.
  /// [pending]: 연습 중 미리 시작한 답변 분석 (없거나 실패한 것은 여기서 다시 분석)
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
    List<Future<AnswerReview>?>? pending,
  });

  /// 누적 연습 기록(오래된 순)을 분석해 반복되는 문제·강점·개선 방향을 만든다.
  Future<GrowthInsight> analyzeGrowth(List<PracticeRecord> records);

  /// 화면 표시용 AI 이름 (예: "Gemini (gemini-3.6-flash)")
  String get label;

  /// env.json 의 키에 따라 사용할 AI 를 고른다: Gemini → Claude → 데모(Mock)
  static final AiCoach instance = create();

  static AiCoach create() {
    const gemini = String.fromEnvironment('GEMINI_API_KEY');
    const claude = String.fromEnvironment('ANTHROPIC_API_KEY');
    if (gemini.isNotEmpty) return ClaudeCoach(GeminiClient(gemini));
    if (claude.isNotEmpty) return ClaudeCoach.withKey(claude);
    return MockCoach();
  }
}

/// API 키 없이 화면 흐름을 확인하기 위한 데모용 코치
class MockCoach implements AiCoach {
  @override
  bool get isLive => false;

  @override
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index) async {
    await Future.delayed(const Duration(milliseconds: 900));
    return MockAi.question(config, index, history.isEmpty ? null : history.last.$2);
  }

  @override
  Future<AnswerReview> reviewAnswer(PracticeConfig config, List<QaTurn> qa, int index) async {
    final a = qa[index].$2;
    if ((a ?? '').trim().isEmpty) return AnswerReview.skipped();
    final invalid = AnswerCheck.problem(a);
    if (invalid != null) return AnswerReview.meaningless(invalid);
    final f = MockAi.evaluate(
      config: config,
      qa: [qa[index]],
      startedAt: DateTime.now(),
      usedVoice: false,
    ).feedbacks.single;
    return AnswerReview(
      score: f.score,
      strength: f.strength,
      problem: f.problem,
      improvedAnswer: f.improvedAnswer,
      reason: f.reason,
      metricScores: {for (final m in Metric.values) m: f.score ?? 0},
    );
  }

  @override
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
    List<Future<AnswerReview>?>? pending,
  }) async {
    await Future.delayed(const Duration(milliseconds: 1800));
    return MockAi.evaluate(config: config, qa: qa, startedAt: startedAt, usedVoice: usedVoice);
  }

  @override
  Future<GrowthInsight> analyzeGrowth(List<PracticeRecord> records) async => MockAi.growthInsight(records);

  @override
  String get label => '데모';
}

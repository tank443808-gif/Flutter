import '../mock_ai.dart';
import '../models.dart';
import 'claude_coach.dart';

/// 질문 1개와 그에 대한 답변 (null = 건너뜀)
typedef QaTurn = (String question, String? answer);

/// 연습 중 AI 역할(면접관·청중·대화 상대)과 최종 평가를 담당한다.
abstract class AiCoach {
  /// 실제 AI 에 연결되어 있는지 (false = 데모 모드)
  bool get isLive;

  /// [history] 를 바탕으로 [index] 번째(0부터) 질문을 만든다.
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index);

  /// 전체 대화를 분석해 결과를 만든다.
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
  });

  /// 실행 시 `--dart-define=ANTHROPIC_API_KEY=...` 가 있으면 Claude, 없으면 데모(Mock)
  static final AiCoach instance = create();

  static AiCoach create() {
    const key = String.fromEnvironment('ANTHROPIC_API_KEY');
    return key.isEmpty ? MockCoach() : ClaudeCoach.withKey(key);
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
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
  }) async {
    await Future.delayed(const Duration(milliseconds: 1800));
    return MockAi.evaluate(config: config, qa: qa, startedAt: startedAt, usedVoice: usedVoice);
  }
}

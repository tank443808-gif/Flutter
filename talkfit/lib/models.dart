import 'package:flutter/material.dart';

/// 연습 분야
enum PracticeType {
  interview('면접', '면접관', Icons.work_outline, '실전 같은 모의 면접으로 질문 대응력을 키워요'),
  presentation('발표', '청중', Icons.co_present_outlined, '청중 앞에서 설명력과 전달력을 연습해요'),
  conversation('대화', '대화 상대', Icons.forum_outlined, '자연스럽게 대화를 이어가는 연습을 해요');

  const PracticeType(this.label, this.aiRole, this.icon, this.description);
  final String label;
  final String aiRole;
  final IconData icon;
  final String description;
}

enum Difficulty {
  easy('쉬움'),
  normal('보통'),
  hard('어려움');

  const Difficulty(this.label);
  final String label;
}

/// 답변 입력 방식 (연습 중 전환 가능)
enum InputMode {
  voice('음성'),
  text('텍스트');

  const InputMode(this.label);
  final String label;
}

/// 음성 입력 방식 (설정)
enum VoiceInputMode {
  manual('수동', '마이크 버튼으로 시작/종료'),
  auto('자동', 'AI 질문이 끝나면 자동으로 듣기 시작');

  const VoiceInputMode(this.label, this.description);
  final String label;
  final String description;
}

/// 6개 평가 항목
enum Metric {
  clarity('명확성', '핵심 내용이 분명하게 전달되는가'),
  specificity('구체성', '구체적인 사례와 근거를 제시하는가'),
  logic('논리성', '답변의 흐름과 근거가 자연스러운가'),
  delivery('전달력', '이해하기 쉽고 효과적으로 전달되는가'),
  creativity('창의성', '독창적인 관점과 해결 방식을 제시하는가'),
  relevance('상황 적합성', '질문과 상황에 적절하게 대응하는가');

  const Metric(this.label, this.description);
  final String label;
  final String description;
}

/// AI(면접관) 목소리 성별
enum VoiceGender {
  auto('자동', '가장 자연스러운 목소리'),
  male('남성', '차분한 남성 면접관'),
  female('여성', '또렷한 여성 면접관');

  const VoiceGender(this.label, this.description);
  final String label;
  final String description;
}

class PracticeConfig {
  const PracticeConfig({
    required this.type,
    this.topic = '',
    this.situation = '',
    this.difficulty = Difficulty.normal,
    this.questionCount = 5,
    this.inputMode = InputMode.voice,
    this.voiceGender = VoiceGender.auto,
    this.voiceId,
    this.voiceName,
  });

  final PracticeType type;
  final String topic;
  final String situation;
  final Difficulty difficulty;
  final int questionCount;
  final InputMode inputMode;

  /// AI 목소리 (연습 설정에서 선택)
  final VoiceGender voiceGender;

  /// 직접 고른 성우 ID (Typecast voice_id). null 이면 성별에 맞춰 자동 선택
  final String? voiceId;

  /// 화면 표시용 성우 이름
  final String? voiceName;

  String get topicLabel => topic.trim().isEmpty ? '자유 주제' : topic.trim();

  /// 목소리 표시 문구 (예: "송진섭 앵커", "남성 · 자동 선택")
  String get voiceLabel => voiceName ?? (voiceGender == VoiceGender.auto ? '자동 선택' : '${voiceGender.label} · 자동 선택');

  /// 목소리만 바꾼 설정 (voiceId 를 null 로 되돌릴 수 있도록 별도 메서드)
  PracticeConfig withVoice(VoiceGender gender, {String? id, String? name}) => PracticeConfig(
    type: type,
    topic: topic,
    situation: situation,
    difficulty: difficulty,
    questionCount: questionCount,
    inputMode: inputMode,
    voiceGender: gender,
    voiceId: id,
    voiceName: name,
  );

  PracticeConfig copyWith({
    PracticeType? type,
    String? topic,
    String? situation,
    Difficulty? difficulty,
    int? questionCount,
    InputMode? inputMode,
  }) {
    return PracticeConfig(
      type: type ?? this.type,
      topic: topic ?? this.topic,
      situation: situation ?? this.situation,
      difficulty: difficulty ?? this.difficulty,
      questionCount: questionCount ?? this.questionCount,
      inputMode: inputMode ?? this.inputMode,
      voiceGender: voiceGender,
      voiceId: voiceId,
      voiceName: voiceName,
    );
  }
}

class ChatMessage {
  const ChatMessage({required this.isAi, required this.text});
  final bool isAi;
  final String text;
}

/// 질문 하나에 대한 피드백
class AnswerFeedback {
  const AnswerFeedback({
    required this.question,
    required this.answer,
    required this.score,
    required this.strength,
    required this.problem,
    required this.improvedAnswer,
    required this.reason,
  });

  final String question;

  /// null 이면 건너뛴 질문
  final String? answer;
  final int? score;
  final String strength;
  final String problem;
  final String improvedAnswer;
  final String reason;

  bool get skipped => answer == null;
}

/// 답변 하나에 대한 분석 (연습 중 답변을 낼 때마다 미리 만든다)
class AnswerReview {
  const AnswerReview({
    required this.score,
    required this.strength,
    required this.problem,
    required this.improvedAnswer,
    required this.reason,
    required this.metricScores,
    this.evidence = const {},
    this.meaningless = false,
    this.skipped = false,
  });

  /// 건너뛴 질문
  factory AnswerReview.skipped() => const AnswerReview(
    score: null,
    strength: '-',
    problem: '답변하지 않고 건너뛴 질문입니다.',
    improvedAnswer: '-',
    reason: '질문 의도를 파악해 결론부터 짧게라도 답하면 평가와 연습에 도움이 됩니다.',
    metricScores: {},
    skipped: true,
  );

  /// 의미 없는 답변 (같은 글자 반복 등) — AI 를 부르지 않고 0점
  factory AnswerReview.meaningless(String problem) => AnswerReview(
    score: 0,
    strength: '-',
    problem: problem,
    improvedAnswer: '-',
    reason: '질문에 맞는 실제 내용(결론, 근거가 되는 경험·사례)을 말해야 평가하고 개선 방향을 드릴 수 있어요.',
    metricScores: const {Metric.clarity: 0, Metric.specificity: 0, Metric.logic: 0, Metric.relevance: 0},
    meaningless: true,
  );

  final int? score;
  final String strength;
  final String problem;
  final String improvedAnswer;
  final String reason;

  /// 이 답변 기준 항목 점수 (평가할 수 없는 항목은 빠짐)
  final Map<Metric, int> metricScores;

  /// 항목별 근거
  final Map<Metric, String> evidence;
  final bool meaningless;
  final bool skipped;
}

/// 개선 추천 하나 (무엇을 · 어떻게)
class GrowthTip {
  const GrowthTip({required this.title, required this.how});
  final String title;
  final String how;
}

/// 누적 연습 기록에 대한 성장 분석 (AI 또는 계산)
class GrowthInsight {
  const GrowthInsight({
    required this.summary,
    required this.recurringProblems,
    required this.strengths,
    required this.recommendations,
    required this.focusMetric,
    required this.byAi,
    this.providerLabel,
  });

  /// 성장 흐름 요약 (2~3문장)
  final String summary;

  /// 반복적으로 나타나는 답변 문제
  final List<String> recurringProblems;

  /// 반복적으로 나타나는 강점
  final List<String> strengths;

  /// 다음 연습을 위한 맞춤 개선 방향
  final List<GrowthTip> recommendations;

  /// 가장 먼저 집중할 평가 항목
  final Metric? focusMetric;

  /// 실제 AI 가 분석했는지 (false = 단순 계산)
  final bool byAi;
  final String? providerLabel;
}

/// 한 번의 연습 결과 (기록 단위)
class PracticeRecord {
  const PracticeRecord({
    required this.id,
    required this.config,
    required this.startedAt,
    required this.endedAt,
    required this.metricScores,
    required this.lowConfidence,
    required this.overall,
    required this.summary,
    required this.strengths,
    required this.weaknesses,
    required this.firstToImprove,
    required this.feedbacks,
    this.metricEvidence = const {},
    this.evaluatedByAi = false,
  });

  final String id;
  final PracticeConfig config;
  final DateTime startedAt;
  final DateTime endedAt;

  /// null = 평가 불가
  final Map<Metric, int?> metricScores;

  /// 근거가 부족해 낮은 신뢰도로 표시할 항목
  final Set<Metric> lowConfidence;
  final int? overall;
  final String summary;
  final List<String> strengths;
  final List<String> weaknesses;
  final String firstToImprove;
  final List<AnswerFeedback> feedbacks;

  /// 항목별 평가 근거 (AI 평가 시)
  final Map<Metric, String> metricEvidence;

  /// 실제 AI가 평가했는지 (false 면 Mock 평가)
  final bool evaluatedByAi;
}

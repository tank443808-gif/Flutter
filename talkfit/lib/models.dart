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

class PracticeConfig {
  const PracticeConfig({
    required this.type,
    this.topic = '',
    this.situation = '',
    this.difficulty = Difficulty.normal,
    this.questionCount = 5,
    this.inputMode = InputMode.voice,
  });

  final PracticeType type;
  final String topic;
  final String situation;
  final Difficulty difficulty;
  final int questionCount;
  final InputMode inputMode;

  String get topicLabel => topic.trim().isEmpty ? '자유 주제' : topic.trim();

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
}

import '../models.dart';
import 'ai_coach.dart';
import 'answer_check.dart';
import 'claude_client.dart';

/// Claude 를 사용하는 실제 AI 코치.
/// 연습 설정(분야·주제·상황·난이도·질문 수·답변 방식)을 프롬프트에 반영한다.
class ClaudeCoach implements AiCoach {
  ClaudeCoach(this._client);
  ClaudeCoach.withKey(String apiKey) : _client = ClaudeClient(apiKey);

  final ClaudeClient _client;

  @override
  bool get isLive => true;

  // ───────────────────────── 질문 생성 ─────────────────────────

  static const _questionSchema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['question', 'is_follow_up'],
    'properties': {
      'question': {'type': 'string', 'description': '사용자에게 할 질문 1개 (한국어)'},
      'is_follow_up': {'type': 'boolean', 'description': '직전 답변을 파고드는 꼬리 질문이면 true'},
    },
  };

  @override
  Future<String> nextQuestion(PracticeConfig config, List<QaTurn> history, int index) async {
    final total = config.questionCount;
    final n = index + 1;
    final stage = n == 1
        ? '첫 질문입니다. 짧은 인사와 함께 연습을 시작하는 질문을 하세요.'
        : n == total
        ? '마지막 질문입니다. 연습을 마무리하는 질문을 하세요.'
        : '중간 질문입니다.';

    final user = StringBuffer()
      ..writeln(_settingsBlock(config))
      ..writeln()
      ..writeln('## 지금까지의 대화')
      ..writeln(history.isEmpty ? '(아직 없음)' : _transcript(history))
      ..writeln()
      ..writeln('## 요청')
      ..writeln('질문 $n/$total 을 만드세요. $stage');

    final json = await _client.createJson(
      system: _interviewerSystem(config.type),
      user: user.toString(),
      schema: _questionSchema,
      effort: 'low', // 대화 흐름이 끊기지 않도록 빠르게
      maxTokens: 4000,
      timeout: const Duration(seconds: 60),
    );
    final q = (json['question'] as String?)?.trim() ?? '';
    if (q.isEmpty) throw const AiException('AI가 질문을 만들지 못했어요. 다시 시도해 주세요.');
    return q;
  }

  static String _interviewerSystem(PracticeType type) {
    final role = switch (type) {
      PracticeType.interview =>
        '''
당신은 실제 기업의 면접관입니다. 지원자(사용자)의 답변을 듣고 역량·경험·직무 적합성을 확인하는 질문을 합니다.
- 연습 주제가 직무·회사·면접 유형이면 그에 맞는 실제 면접 질문을 하세요.
- 답변에서 나온 경험·수치·주장을 근거로 꼬리 질문을 할 수 있습니다.''',
      PracticeType.presentation =>
        '''
당신은 사용자의 발표를 듣는 청중입니다. 사용자는 발표자이며, 당신은 발표 내용을 이해하려는 질문과 반응을 합니다.
- 첫 질문에서는 발표를 시작하도록 요청하세요.
- 이후에는 이해가 안 되는 부분, 근거, 사례, 적용 방법 등을 청중 입장에서 질문하세요.''',
      PracticeType.conversation =>
        '''
당신은 사용자와 자연스럽게 대화하는 대화 상대입니다. 친근한 말투로 반응하고 대화를 이어갑니다.
- 사용자의 이전 말에 짧게 공감하거나 반응한 뒤 질문으로 대화를 이어가세요.''',
    };

    return '''
TalkFit 은 커뮤니케이션 연습 서비스입니다. 당신은 연습 상대 역할을 맡습니다.

$role

## 진행 규칙
- 한 번에 질문 하나만 합니다. 1~3문장, 실제로 말하듯 자연스럽게 작성하세요.
- 연습 중에는 답변을 평가하거나 점수를 말하지 않습니다. 평가는 연습이 끝난 뒤 따로 합니다.
- 이미 한 질문을 반복하지 마세요.
- 직전 답변이 모호하거나 너무 짧으면 그 부분을 구체적으로 묻는 꼬리 질문을 하세요.
- 사용자가 질문을 건너뛰었으면 다그치지 말고 다른 질문으로 넘어가세요.
- 사용자가 입력한 상황 설명과 주제를 대화에 반영하세요.
- 질문 수가 정해져 있으므로 남은 질문 수에 맞춰 중요한 내용을 먼저 다루세요.

## 난이도 기준
- 쉬움: 기본적이고 일반적인 질문, 부드러운 어조, 꼬리 질문은 최소화.
- 보통: 경험과 구체적 사례를 묻는 질문, 답변에 따라 적절히 꼬리 질문.
- 어려움: 압박 면접 수준. 답변의 허점·근거 부족을 파고들고, 수치·결과·대안을 요구하는 날카로운 꼬리 질문.

반드시 한국어로 작성하세요.''';
  }

  // ───────────────────────── 최종 평가 ─────────────────────────

  static const _metricKeys = ['clarity', 'specificity', 'logic', 'delivery', 'creativity', 'relevance'];

  static const _evaluationSchema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['summary', 'strengths', 'weaknesses', 'first_to_improve', 'metrics', 'answers'],
    'properties': {
      'summary': {'type': 'string', 'description': '전체 평가 1~2문장'},
      'strengths': {
        'type': 'array',
        'items': {'type': 'string'},
        'description': '주요 강점 1~3개',
      },
      'weaknesses': {
        'type': 'array',
        'items': {'type': 'string'},
        'description': '주요 약점 1~3개',
      },
      'first_to_improve': {'type': 'string', 'description': '가장 먼저 개선할 부분과 구체적 방법'},
      'metrics': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['metric', 'evaluable', 'score', 'low_confidence', 'evidence'],
          'properties': {
            'metric': {'type': 'string', 'enum': _metricKeys},
            'evaluable': {'type': 'boolean', 'description': '근거가 충분해 평가할 수 있으면 true'},
            'score': {'type': 'integer', 'description': '0~100. evaluable 이 false 면 0'},
            'low_confidence': {'type': 'boolean'},
            'evidence': {'type': 'string', 'description': '점수의 근거 (답변 내용을 인용해 한 문장)'},
          },
        },
      },
      'answers': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['question_index', 'score', 'strength', 'problem', 'improved_answer', 'reason'],
          'properties': {
            'question_index': {'type': 'integer', 'description': '1부터 시작하는 질문 번호'},
            'score': {'type': 'integer', 'description': '0~100. 건너뛴 질문은 0'},
            'strength': {'type': 'string'},
            'problem': {'type': 'string'},
            'improved_answer': {'type': 'string', 'description': '원래 답변의 의도를 유지한 개선 답변 예시'},
            'reason': {'type': 'string', 'description': '무엇을 어떤 순서로 바꿨고 왜 나아지는지'},
          },
        },
      },
    },
  };

  static const _evaluatorSystem = '''
당신은 TalkFit 의 커뮤니케이션 코치입니다. 연습이 끝난 대화 전체를 읽고 사용자의 답변을 평가합니다.

## 평가 항목 (각 0~100점)
- clarity(명확성): 핵심 메시지가 분명하게 전달되는가
- specificity(구체성): 사례·수치·경험 등 구체적 근거를 제시하는가
- logic(논리성): 주장과 근거가 연결되고 답변 구조가 자연스러운가
- delivery(전달력): 이해하기 쉬운 표현과 문장 구성인가
- creativity(창의성): 자신만의 관점이나 새로운 해결 방식을 보이는가
- relevance(상황 적합성): 질문 의도와 주어진 상황에 맞게 대응했는가

## 평가 원칙
- 답변 내용만으로 판단할 수 없는 것은 추측하지 마세요. 근거가 부족한 항목은 evaluable=false 로 두거나, 평가하되 low_confidence=true 로 표시하세요.
- 전달력: 이 평가는 텍스트(음성은 받아쓰기된 텍스트)만 보고 합니다. 말투·속도·발음 등 음성 특성은 판단할 수 없으므로 문장 표현 기준으로만 평가하고 low_confidence=true 로 표시하세요.
- 난이도 설정을 기준에 반영하세요. 어려움일수록 근거·논리의 기준을 엄격하게 적용합니다.
- 건너뛴 질문은 score=0 으로 두고, 어떻게 답하면 좋았을지 개선 답변 예시를 제시하세요.
- 피드백은 "더 자세히 말하세요" 같은 막연한 말 대신, 무엇을 추가하고 어떤 순서로 말해야 하는지 구체적으로 쓰세요.
- 개선 답변은 사용자가 말한 사실과 의도를 유지하고, 없는 경력이나 수치를 지어내지 마세요. 필요한 경우 "[구체적 수치]"처럼 자리표시로 남기세요.
- 같은 글자 반복, 자음·모음만 입력, 질문과 무관한 말 등 의미 없는 답변은 길이와 상관없이 0~5점으로 평가하고, 그 이유를 problem 에 분명히 쓰세요. '[자동 검사: …]' 표시가 붙은 답변이 이런 경우입니다.
- 항목 점수는 의미 있는 답변만을 근거로 매기세요. 의미 있는 답변이 거의 없으면 근거가 부족한 항목은 evaluable=false 로 두세요. 의미 없는 답변이 섞여 있으면 그만큼 상황 적합성·명확성 점수를 낮추세요.
- 답변에 없는 경험이나 의도를 지어내 칭찬하지 마세요. 잘한 점이 없으면 strength 에 '-' 를 쓰세요.
- metrics 에는 6개 항목을 모두 한 번씩 넣고, answers 에는 모든 질문을 순서대로 넣으세요.

반드시 한국어로 작성하세요.''';

  @override
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
  }) async {
    final answered = qa.where((e) => (e.$2 ?? '').trim().isNotEmpty).length;
    final meaningful = qa.where((e) => AnswerCheck.isMeaningful(e.$2)).length;

    // 평가할 내용이 하나도 없으면 AI 를 부르지 않고(비용 절약) 평가 불가로 처리
    if (meaningful == 0) return _unevaluable(config, qa, startedAt, answered: answered);

    final user = StringBuffer()
      ..writeln(_settingsBlock(config))
      ..writeln('- 실제 답변 방식: ${usedVoice ? '음성 인식(받아쓰기) 포함' : '텍스트 입력만 사용'}')
      ..writeln()
      ..writeln('## 대화 기록 (질문 ${qa.length}개, 답변 $answered개)')
      ..writeln(qa.isEmpty ? '(질문 없음)' : _transcript(qa, numbered: true))
      ..writeln()
      ..writeln('위 대화를 평가 원칙에 따라 평가하세요.');

    final json = await _client.createJson(
      system: _evaluatorSystem,
      user: user.toString(),
      schema: _evaluationSchema,
      effort: 'medium',
      maxTokens: 16000,
      timeout: const Duration(seconds: 180),
    );

    // ── 항목별 점수 ──
    final scores = {for (final m in Metric.values) m: null as int?};
    final evidence = <Metric, String>{};
    final low = <Metric>{};
    for (final raw in (json['metrics'] as List? ?? const []).whereType<Map>()) {
      final i = _metricKeys.indexOf(raw['metric'] as String? ?? '');
      if (i < 0) continue;
      final m = Metric.values[i];
      if (raw['evaluable'] == true && meaningful > 0) {
        scores[m] = (raw['score'] as num? ?? 0).round().clamp(0, 100);
      }
      if (raw['low_confidence'] == true) low.add(m);
      final ev = (raw['evidence'] as String? ?? '').trim();
      if (ev.isNotEmpty) evidence[m] = ev;
    }

    // 종합 점수: 평가 가능한 항목의 동일 가중치 평균 (PRD 6.4)
    final valid = scores.values.whereType<int>().toList();
    final overall = valid.isEmpty ? null : (valid.reduce((a, b) => a + b) / valid.length).round();

    // ── 질문별 피드백 ──
    final byIndex = {
      for (final raw in (json['answers'] as List? ?? const []).whereType<Map>())
        (raw['question_index'] as num? ?? 0).toInt(): raw,
    };
    final feedbacks = [
      for (var i = 0; i < qa.length; i++)
        () {
          final raw = byIndex[i + 1] ?? const {};
          final skipped = (qa[i].$2 ?? '').trim().isEmpty;
          final invalid = skipped ? null : AnswerCheck.problem(qa[i].$2);
          return AnswerFeedback(
            question: qa[i].$1,
            answer: skipped ? null : qa[i].$2,
            // 의미 없는 답변은 AI 응답과 관계없이 0점 (안전장치)
            score: skipped ? null : (invalid != null ? 0 : (raw['score'] as num? ?? 0).round().clamp(0, 100)),
            strength: invalid != null ? '-' : raw['strength'] as String? ?? '-',
            problem: invalid ?? raw['problem'] as String? ?? '-',
            improvedAnswer: raw['improved_answer'] as String? ?? '-',
            reason: raw['reason'] as String? ?? '-',
          );
        }(),
    ];

    List<String> strings(Object? v) =>
        (v as List? ?? const []).whereType<String>().where((s) => s.trim().isNotEmpty).toList();

    return PracticeRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      config: config,
      startedAt: startedAt,
      endedAt: DateTime.now(),
      metricScores: scores,
      lowConfidence: low,
      overall: overall,
      summary: (json['summary'] as String?)?.trim().isNotEmpty == true
          ? json['summary'] as String
          : '평가 결과를 요약하지 못했어요.',
      strengths: strings(json['strengths']),
      weaknesses: strings(json['weaknesses']),
      firstToImprove: (json['first_to_improve'] as String?) ?? '',
      feedbacks: feedbacks,
      metricEvidence: evidence,
      evaluatedByAi: true,
    );
  }

  // ───────────────────────── 공통 ─────────────────────────

  /// 연습 설정을 AI 에게 전달하는 블록
  static String _settingsBlock(PracticeConfig c) {
    final situation = c.situation.trim();
    return '''
## 연습 설정
- 연습 분야: ${c.type.label} (AI 역할: ${c.type.aiRole})
- 연습 주제: ${c.topic.trim().isEmpty ? '지정 없음 (분야에 맞는 일반적인 주제)' : c.topic.trim()}
- 상황 설명: ${situation.isEmpty ? '없음' : situation}
- 난이도: ${c.difficulty.label}
- 전체 질문 수: ${c.questionCount}개
- 사용자 답변 방식: ${c.inputMode == InputMode.voice ? '음성(받아쓰기된 텍스트로 전달됨, 오타·띄어쓰기 오류가 있을 수 있음)' : '텍스트 입력'}''';
  }

  /// 평가용 대화 기록에서 의미 없는 답변 옆에 자동 검사 결과를 붙인다.
  static String _checkNote(String? answer, bool forEvaluation) {
    if (!forEvaluation || answer == null || answer.trim().isEmpty) return '';
    final p = AnswerCheck.problem(answer);
    return p == null ? '' : '  [자동 검사: $p]';
  }

  /// 의미 있는 답변이 하나도 없을 때: 점수를 지어내지 않고 평가 불가로 안내
  static PracticeRecord _unevaluable(
    PracticeConfig config,
    List<QaTurn> qa,
    DateTime startedAt, {
    required int answered,
  }) {
    const guide = '질문에 맞게 결론 → 근거가 되는 경험·사례 → 마무리 순서로 2~4문장 정도 답해 보세요.';
    return PracticeRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      config: config,
      startedAt: startedAt,
      endedAt: DateTime.now(),
      metricScores: {for (final m in Metric.values) m: null},
      lowConfidence: const {},
      overall: null,
      summary: answered == 0 ? '답변한 질문이 없어 평가할 수 없어요.' : '의미 있는 내용의 답변이 없어 평가할 수 없어요. 질문에 맞는 내용을 말하거나 입력해 보세요.',
      strengths: const [],
      weaknesses: const ['질문에 대한 실제 답변 내용이 없음'],
      firstToImprove: '먼저 질문에 맞는 내용으로 답변해 보세요. $guide',
      feedbacks: [
        for (final e in qa)
          AnswerFeedback(
            question: e.$1,
            answer: (e.$2 ?? '').trim().isEmpty ? null : e.$2,
            score: (e.$2 ?? '').trim().isEmpty ? null : 0,
            strength: '-',
            problem: (e.$2 ?? '').trim().isEmpty ? '답변하지 않고 건너뛴 질문입니다.' : AnswerCheck.problem(e.$2)!,
            improvedAnswer: '-',
            reason: guide,
          ),
      ],
      evaluatedByAi: true,
    );
  }

  static String _transcript(List<QaTurn> qa, {bool numbered = false}) {
    final b = StringBuffer();
    for (var i = 0; i < qa.length; i++) {
      final prefix = numbered ? '[질문 ${i + 1}] ' : '';
      b
        ..writeln('${prefix}AI: ${qa[i].$1}')
        ..writeln('사용자: ${qa[i].$2 ?? '(건너뜀)'}${_checkNote(qa[i].$2, numbered)}');
    }
    return b.toString().trimRight();
  }
}

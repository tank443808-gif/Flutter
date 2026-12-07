import '../models.dart';
import 'ai_coach.dart';
import 'answer_check.dart';
import 'claude_client.dart';
import 'llm_client.dart';

/// Claude 를 사용하는 실제 AI 코치.
/// 연습 설정(분야·주제·상황·난이도·질문 수·답변 방식)을 프롬프트에 반영한다.
class ClaudeCoach implements AiCoach {
  ClaudeCoach(this._client);
  ClaudeCoach.withKey(String apiKey) : _client = ClaudeClient(apiKey);

  final JsonLlmClient _client;

  @override
  bool get isLive => true;

  @override
  String get label => _client.label;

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

  // ───────────────────────── 답변 분석 ─────────────────────────
  // 답변을 낼 때마다 그 답변만 미리 분석(reviewAnswer)하고,
  // 연습이 끝나면 결과를 모아 짧은 종합 요약만 만든다(evaluate).
  // → 마지막 대기 시간 = 남은 답변 분석 + 짧은 요약

  static const _metricKeys = ['clarity', 'specificity', 'logic', 'delivery', 'creativity', 'relevance'];

  static const _reviewSchema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['score', 'strength', 'problem', 'improved_answer', 'reason', 'metrics'],
    'properties': {
      'score': {'type': 'integer', 'description': '이 답변의 점수 0~100 (점수 기준표에 따름)'},
      'strength': {'type': 'string', 'description': '잘한 점 한 문장. 없으면 "-"'},
      'problem': {'type': 'string', 'description': '가장 중요한 문제점 한두 문장'},
      'improved_answer': {'type': 'string', 'description': '원래 답변의 사실과 의도를 유지한 개선 답변 예시'},
      'reason': {'type': 'string', 'description': '무엇을 어떤 순서로 바꿨고 왜 나아지는지'},
      'metrics': {
        'type': 'array',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['metric', 'evaluable', 'score', 'evidence'],
          'properties': {
            'metric': {'type': 'string', 'enum': _metricKeys},
            'evaluable': {'type': 'boolean', 'description': '이 답변만으로 판단할 근거가 있으면 true'},
            'score': {'type': 'integer', 'description': '0~100. evaluable 이 false 면 0'},
            'evidence': {'type': 'string', 'description': '점수 근거 한 문장 (답변 내용을 근거로)'},
          },
        },
      },
    },
  };

  static const _reviewSystem = '''
당신은 TalkFit 의 커뮤니케이션 코치입니다. 연습 중 사용자가 한 답변 하나를 평가합니다.

## 평가 항목 (각 0~100점)
- clarity(명확성): 핵심 메시지가 분명하게 전달되는가
- specificity(구체성): 사례·수치·경험 등 구체적 근거를 제시하는가
- logic(논리성): 주장과 근거가 연결되고 답변 구조가 자연스러운가
- delivery(전달력): 이해하기 쉬운 표현과 문장 구성인가
- creativity(창의성): 자신만의 관점이나 새로운 해결 방식을 보이는가
- relevance(상황 적합성): 질문 의도와 주어진 상황에 맞게 대응했는가

## 점수 기준표 (답변 점수와 항목 점수 모두)
- 90~100: 결론·근거·구체적 결과가 모두 갖춰져 실제 면접에서 바로 통할 수준
- 70~89: 핵심은 분명하지만 근거·구조·구체성 중 하나가 부족
- 50~69: 질문에 답했지만 근거나 구조가 약함
- 30~49: 질문 의도를 일부만 다루거나 내용이 모호함
- 0~29: 질문과 무관하거나 내용이 거의 없음
- 한두 문장의 짧은 답변은 근거가 충분하지 않으면 80점을 넘기지 마세요. 점수를 후하게 주지 마세요.

## 평가 원칙
- 답변 내용만으로 판단할 수 없는 항목은 evaluable=false 로 두세요(추측 금지).
- 전달력은 텍스트(음성은 받아쓰기)만 보고 문장 표현 기준으로 평가하세요.
- 난이도 설정을 반영하세요. 어려움일수록 근거·논리 기준을 엄격하게 적용합니다.
- 피드백은 막연한 말 대신, 무엇을 추가하고 어떤 순서로 말해야 하는지 구체적으로 쓰세요.
- 개선 답변은 사용자가 말한 사실과 의도를 유지하고, 없는 경력·수치는 지어내지 말고 "[구체적 수치]"처럼 자리표시로 남기세요.
- 답변에 없는 경험을 지어내 칭찬하지 마세요.
- metrics 에는 6개 항목을 모두 한 번씩 넣으세요.

반드시 한국어로 작성하세요.''';

  @override
  Future<AnswerReview> reviewAnswer(PracticeConfig config, List<QaTurn> qa, int index) async {
    final (question, answer) = qa[index];
    if ((answer ?? '').trim().isEmpty) return AnswerReview.skipped();
    final invalid = AnswerCheck.problem(answer);
    if (invalid != null) return AnswerReview.meaningless(invalid); // AI 호출 없이 0점

    final user = StringBuffer()
      ..writeln(_settingsBlock(config))
      ..writeln();
    if (index > 0) {
      user
        ..writeln('## 앞선 대화 (참고용)')
        ..writeln(_transcript(qa.sublist(0, index)))
        ..writeln();
    }
    user
      ..writeln('## 평가할 답변 (질문 ${index + 1})')
      ..writeln('AI: $question')
      ..writeln('사용자: $answer')
      ..writeln()
      ..writeln('이 답변 하나를 점수 기준표와 평가 원칙에 따라 평가하세요.');

    final json = await _client.createJson(
      system: _reviewSystem,
      user: user.toString(),
      schema: _reviewSchema,
      effort: 'medium',
      maxTokens: 6000,
      timeout: const Duration(seconds: 45),
    );

    final metricScores = <Metric, int>{};
    final evidence = <Metric, String>{};
    for (final raw in (json['metrics'] as List? ?? const []).whereType<Map>()) {
      final i = _metricKeys.indexOf(raw['metric'] as String? ?? '');
      if (i < 0) continue;
      final m = Metric.values[i];
      if (raw['evaluable'] == true) metricScores[m] = (raw['score'] as num? ?? 0).round().clamp(0, 100);
      final ev = (raw['evidence'] as String? ?? '').trim();
      if (ev.isNotEmpty) evidence[m] = ev;
    }
    String text(String key) {
      final v = (json[key] as String? ?? '').trim();
      return v.isEmpty ? '-' : v;
    }

    return AnswerReview(
      score: (json['score'] as num? ?? 0).round().clamp(0, 100),
      strength: text('strength'),
      problem: text('problem'),
      improvedAnswer: text('improved_answer'),
      reason: text('reason'),
      metricScores: metricScores,
      evidence: evidence,
    );
  }

  static const _summarySchema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['summary', 'strengths', 'weaknesses', 'first_to_improve'],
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
      'first_to_improve': {'type': 'string', 'description': '가장 먼저 개선할 부분과 구체적 방법 한두 문장'},
    },
  };

  static const _summarySystem = '''
당신은 TalkFit 의 커뮤니케이션 코치입니다. 답변별 평가 결과를 읽고 연습 전체를 짧게 종합합니다.
- 주어진 점수와 문제점만 근거로 삼고 새로 지어내지 마세요.
- 의미 없는 답변이나 건너뛴 질문이 있으면 그 점을 약점에 포함하세요.
- 반드시 한국어로 간결하게 작성하세요.''';

  /// 종합 요약을 기다리는 최대 시간. 넘으면 점수 기반 요약으로 대신한다.
  static const summaryTimeLimit = Duration(seconds: 20);

  @override
  Future<PracticeRecord> evaluate({
    required PracticeConfig config,
    required List<QaTurn> qa,
    required DateTime startedAt,
    required bool usedVoice,
    List<Future<AnswerReview>?>? pending,
  }) async {
    final answered = qa.where((e) => (e.$2 ?? '').trim().isNotEmpty).length;
    final meaningful = qa.where((e) => AnswerCheck.isMeaningful(e.$2)).length;

    // 평가할 내용이 하나도 없으면 AI 를 부르지 않고(비용 절약) 평가 불가로 처리
    if (meaningful == 0) return _unevaluable(config, qa, startedAt, answered: answered);

    // ── 답변별 분석: 미리 시작한 것은 기다리고, 없거나 실패한 것은 지금 (동시에) 분석 ──
    Future<AnswerReview> reviewOf(int i) async {
      final early = (pending != null && i < pending.length) ? pending[i] : null;
      if (early != null) {
        try {
          return await early;
        } catch (_) {
          // 미리 한 분석이 실패했으면 아래에서 다시 시도
        }
      }
      return reviewAnswer(config, qa, i);
    }

    final reviews = await Future.wait([for (var i = 0; i < qa.length; i++) reviewOf(i)]);

    // ── 항목별 점수: 답변별 점수의 평균 (의미 없는 답변은 0점으로 포함) ──
    final scores = <Metric, int?>{};
    final evidence = <Metric, String>{};
    for (final m in Metric.values) {
      final values = [for (final r in reviews) ?r.metricScores[m]];
      scores[m] = values.isEmpty ? null : (values.reduce((a, b) => a + b) / values.length).round();
      // 근거: 가장 낮은 점수를 받은 답변의 근거 (개선할 이유를 보여주기 위해)
      final withEvidence = reviews.where((r) => r.evidence[m] != null && r.metricScores[m] != null).toList()
        ..sort((a, b) => a.metricScores[m]!.compareTo(b.metricScores[m]!));
      if (withEvidence.isNotEmpty) evidence[m] = withEvidence.first.evidence[m]!;
    }
    final low = <Metric>{if (!usedVoice) Metric.delivery, if (meaningful < 2) Metric.creativity};
    final valid = scores.values.whereType<int>().toList();
    final overall = valid.isEmpty ? null : (valid.reduce((a, b) => a + b) / valid.length).round();

    final feedbacks = [
      for (var i = 0; i < qa.length; i++)
        AnswerFeedback(
          question: qa[i].$1,
          answer: reviews[i].skipped ? null : qa[i].$2,
          score: reviews[i].score,
          strength: reviews[i].strength,
          problem: reviews[i].problem,
          improvedAnswer: reviews[i].improvedAnswer,
          reason: reviews[i].reason,
        ),
    ];

    // ── 종합 요약: 짧은 호출, 늦거나 실패하면 점수 기반 요약 ──
    final summary = await _summarize(
      config,
      feedbacks,
      scores,
      overall,
    ).timeout(summaryTimeLimit, onTimeout: () => _localSummary(scores, overall, feedbacks));

    return PracticeRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      config: config,
      startedAt: startedAt,
      endedAt: DateTime.now(),
      metricScores: scores,
      lowConfidence: low,
      overall: overall,
      summary: summary.summary,
      strengths: summary.strengths,
      weaknesses: summary.weaknesses,
      firstToImprove: summary.firstToImprove,
      feedbacks: feedbacks,
      metricEvidence: evidence,
      evaluatedByAi: true,
    );
  }

  Future<_Summary> _summarize(
    PracticeConfig config,
    List<AnswerFeedback> feedbacks,
    Map<Metric, int?> scores,
    int? overall,
  ) async {
    final b = StringBuffer()
      ..writeln(_settingsBlock(config))
      ..writeln()
      ..writeln('## 점수')
      ..writeln('- 종합 $overall점 · ${Metric.values.map((m) => '${m.label} ${scores[m] ?? '평가불가'}').join(', ')}')
      ..writeln()
      ..writeln('## 답변별 평가');
    for (var i = 0; i < feedbacks.length; i++) {
      final f = feedbacks[i];
      b.writeln('${i + 1}. ${f.skipped ? '건너뜀' : '${f.score}점'} · 잘한 점: ${f.strength} · 문제점: ${f.problem}');
    }
    try {
      final json = await _client.createJson(
        system: _summarySystem,
        user: b.toString(),
        schema: _summarySchema,
        effort: 'low',
        maxTokens: 3000,
        timeout: summaryTimeLimit,
      );
      List<String> strings(Object? v) =>
          (v as List? ?? const []).whereType<String>().where((s) => s.trim().isNotEmpty).toList();
      final summary = (json['summary'] as String? ?? '').trim();
      if (summary.isEmpty) return _localSummary(scores, overall, feedbacks);
      return _Summary(
        summary: summary,
        strengths: strings(json['strengths']),
        weaknesses: strings(json['weaknesses']),
        firstToImprove: (json['first_to_improve'] as String? ?? '').trim(),
      );
    } catch (_) {
      return _localSummary(scores, overall, feedbacks);
    }
  }

  /// AI 요약이 늦거나 실패했을 때: 점수와 답변별 문제점으로 만든 요약
  static _Summary _localSummary(Map<Metric, int?> scores, int? overall, List<AnswerFeedback> feedbacks) {
    final sorted = scores.entries.where((e) => e.value != null).toList()..sort((a, b) => b.value!.compareTo(a.value!));
    final worst = feedbacks.where((f) => !f.skipped && f.score != null).toList()
      ..sort((a, b) => a.score!.compareTo(b.score!));
    return _Summary(
      summary: overall == null
          ? '평가할 수 있는 답변이 부족해요.'
          : overall >= 80
          ? '전반적으로 안정적인 답변이었어요. 질문별 피드백으로 세부를 다듬어 보세요.'
          : overall >= 60
          ? '핵심은 전달됐지만 근거와 구조를 보완하면 더 좋아져요.'
          : '답변의 구체성과 구조를 집중적으로 연습해 보세요.',
      strengths: sorted.take(2).map((e) => '${e.key.label} ${e.value}점').toList(),
      weaknesses: sorted.reversed.take(2).map((e) => '${e.key.label} ${e.value}점').toList(),
      firstToImprove: worst.isEmpty ? '' : worst.first.problem,
    );
  }

  // ───────────────────────── 성장 분석 ─────────────────────────

  static const _growthSchema = {
    'type': 'object',
    'additionalProperties': false,
    'required': ['summary', 'recurring_problems', 'strengths', 'recommendations', 'focus_metric'],
    'properties': {
      'summary': {'type': 'string', 'description': '성장 흐름 요약 2~3문장 (점수 변화와 그 이유)'},
      'recurring_problems': {
        'type': 'array',
        'items': {'type': 'string'},
        'description': '여러 연습에서 반복된 답변 문제 1~3개 (구체적으로)',
      },
      'strengths': {
        'type': 'array',
        'items': {'type': 'string'},
        'description': '반복적으로 나타난 강점 1~3개',
      },
      'recommendations': {
        'type': 'array',
        'description': '다음 연습을 위한 맞춤 개선 방향 2~3개',
        'items': {
          'type': 'object',
          'additionalProperties': false,
          'required': ['title', 'how'],
          'properties': {
            'title': {'type': 'string', 'description': '짧은 제목'},
            'how': {'type': 'string', 'description': '다음 연습에서 실제로 해 볼 구체적인 방법'},
          },
        },
      },
      'focus_metric': {'type': 'string', 'enum': _metricKeys, 'description': '가장 먼저 집중할 평가 항목'},
    },
  };

  static const _growthSystem = '''
당신은 TalkFit 의 커뮤니케이션 코치입니다. 사용자의 누적 연습 기록을 읽고 성장 상태를 분석합니다.

## 원칙
- 기록에 있는 점수·피드백만 근거로 삼고, 기록에 없는 내용을 추측하지 마세요.
- 한 번만 나온 문제보다 여러 연습에서 반복된 패턴을 우선하세요.
- 이전 연습 대비 나아진 점과 여전히 부족한 점을 구분하세요.
- 개선 방향은 "더 자세히 말하세요" 같은 막연한 말 대신, 다음 연습에서 바로 해 볼 수 있는 구체적인 방법으로 쓰세요.
- 반드시 한국어로, 사용자에게 말하듯 친근하지만 전문적으로 작성하세요.''';

  @override
  Future<GrowthInsight> analyzeGrowth(List<PracticeRecord> records) async {
    final scored = records.where((r) => r.overall != null).toList();
    final b = StringBuffer()..writeln('## 연습 기록 (오래된 순, 총 ${scored.length}회)');
    for (var i = 0; i < scored.length; i++) {
      final r = scored[i];
      final metrics = Metric.values.map((m) => '${m.label} ${r.metricScores[m] ?? '평가불가'}').join(', ');
      b
        ..writeln()
        ..writeln('### ${i + 1}회차 · ${r.startedAt.year}-${r.startedAt.month}-${r.startedAt.day}')
        ..writeln('- 분야/주제: ${r.config.type.label} / ${r.config.topicLabel} (난이도 ${r.config.difficulty.label})')
        ..writeln('- 종합 ${r.overall}점 · $metrics')
        ..writeln('- 강점: ${r.strengths.join(', ')}')
        ..writeln('- 약점: ${r.weaknesses.join(', ')}')
        ..writeln('- 먼저 개선할 부분: ${r.firstToImprove}');
      final problems = r.feedbacks.where((f) => !f.skipped && f.problem != '-').map((f) => f.problem).take(3);
      if (problems.isNotEmpty) b.writeln('- 질문별 문제점: ${problems.join(' / ')}');
    }
    b
      ..writeln()
      ..writeln('위 기록을 원칙에 따라 분석하세요.');

    final json = await _client.createJson(
      system: _growthSystem,
      user: b.toString(),
      schema: _growthSchema,
      effort: 'medium',
      maxTokens: 8000,
      timeout: const Duration(seconds: 180),
    );

    List<String> strings(Object? v) =>
        (v as List? ?? const []).whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    final focusIndex = _metricKeys.indexOf(json['focus_metric'] as String? ?? '');
    return GrowthInsight(
      summary: (json['summary'] as String? ?? '').trim(),
      recurringProblems: strings(json['recurring_problems']),
      strengths: strings(json['strengths']),
      recommendations: [
        for (final raw in (json['recommendations'] as List? ?? const []).whereType<Map>())
          GrowthTip(title: '${raw['title'] ?? ''}', how: '${raw['how'] ?? ''}'),
      ],
      focusMetric: focusIndex < 0 ? null : Metric.values[focusIndex],
      byAi: true,
      providerLabel: _client.label,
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

class _Summary {
  const _Summary({
    required this.summary,
    required this.strengths,
    required this.weaknesses,
    required this.firstToImprove,
  });
  final String summary;
  final List<String> strengths;
  final List<String> weaknesses;
  final String firstToImprove;
}

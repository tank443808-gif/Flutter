import 'dart:math';

import 'ai/answer_check.dart';
import 'models.dart';

/// 실제 AI 연동 전까지 사용하는 임시 질문/평가 생성기.
/// 화면 흐름과 상태 변화를 확인하기 위한 용도이며, 이후 API 호출로 교체한다.
class MockAi {
  MockAi._();

  static const _questions = {
    PracticeType.interview: [
      '간단하게 자기소개 부탁드립니다.',
      '{topic} 분야에 지원하게 된 동기는 무엇인가요?',
      '가장 어려웠던 프로젝트 경험과 그 문제를 어떻게 해결했는지 말씀해 주세요.',
      '팀원과 의견이 충돌했던 경험이 있다면 어떻게 대처했나요?',
      '본인의 가장 큰 강점과 약점은 무엇인가요?',
      '입사 후 5년 뒤 어떤 모습이 되고 싶으신가요?',
      '실패했던 경험과 그로부터 배운 점을 말씀해 주세요.',
      '최근에 새롭게 배운 것이 있다면 소개해 주세요.',
      '우리 회사가 당신을 뽑아야 하는 이유는 무엇인가요?',
      '마지막으로 하고 싶은 말씀이 있으신가요?',
    ],
    PracticeType.presentation: [
      '{topic}에 대해 발표를 시작해 주세요. 먼저 핵심 내용을 한 문장으로 요약해 주시겠어요?',
      '이 주제가 청중에게 왜 중요한지 설명해 주세요.',
      '방금 말씀하신 내용을 뒷받침하는 사례나 데이터가 있을까요?',
      '처음 듣는 사람도 이해할 수 있도록 비유를 들어 설명해 주세요.',
      '예상되는 반대 의견에는 어떻게 답하시겠어요?',
      '이 내용을 실제로 적용하려면 어떤 단계가 필요한가요?',
      '발표에서 가장 강조하고 싶은 한 가지는 무엇인가요?',
      '청중이 오늘 발표 후 무엇을 기억하길 바라나요?',
      '시간이 1분만 남았다면 어떻게 마무리하시겠어요?',
      '마지막으로 결론을 정리해 주세요.',
    ],
    PracticeType.conversation: [
      '안녕하세요! 오늘 하루는 어떻게 보내셨어요?',
      '요즘 관심 있게 보고 있는 {topic} 이야기가 있으세요?',
      '주말에는 주로 무엇을 하면서 시간을 보내세요?',
      '최근에 기억에 남는 일이 있었나요?',
      '그때 어떤 기분이 드셨어요?',
      '추천하고 싶은 장소나 음식이 있으세요?',
      '스트레스를 받을 때는 어떻게 푸시나요?',
      '올해 꼭 해보고 싶은 일이 있다면요?',
      '어렸을 때 꿈은 무엇이었어요?',
      '오늘 대화 즐거웠어요. 마지막으로 하고 싶은 이야기가 있나요?',
    ],
  };

  static const _sampleAnswers = {
    PracticeType.interview:
        '저는 문제를 끝까지 파고드는 성격입니다. 지난 프로젝트에서 서버 응답 속도가 느린 문제를 발견했고, 원인을 분석해 캐시를 도입한 결과 응답 시간을 40퍼센트 줄였습니다.',
    PracticeType.presentation: '핵심은 작은 습관이 큰 변화를 만든다는 것입니다. 실제로 하루 10분 복습을 한 그룹은 한 달 뒤 기억률이 두 배 높았습니다.',
    PracticeType.conversation: '오늘은 오랜만에 친구를 만나서 카페에 다녀왔어요. 날씨가 좋아서 산책도 조금 했는데 기분이 정말 좋았어요.',
  };

  /// 음성 인식 시뮬레이션에 사용할 예시 답변
  static String sampleAnswer(PracticeType type) => _sampleAnswers[type]!;

  static String question(PracticeConfig config, int index, String? prevAnswer) {
    final list = _questions[config.type]!;
    var q = list[index % list.length];
    final topic = config.topic.trim().isEmpty ? '이' : config.topic.trim();
    q = q.replaceAll('{topic}', topic);

    // 이전 답변이 짧으면 후속 질문 형태로 보완 요청 (F-011 흉내)
    if (prevAnswer != null && prevAnswer.trim().length < 30 && index > 0) {
      return '방금 답변을 조금 더 구체적으로 들려주시겠어요? 이어서, $q';
    }
    if (config.difficulty == Difficulty.hard && index > 0) {
      return '$q 근거를 들어 논리적으로 설명해 주세요.';
    }
    return q;
  }

  static int _answerScore(String answer, Random rnd) {
    final len = answer.trim().length;
    final base = 45 + min(len, 160) * 0.3; // 길고 구체적일수록 높게
    return (base + rnd.nextInt(11) - 5).round().clamp(0, 100);
  }

  static PracticeRecord evaluate({
    required PracticeConfig config,
    required List<(String question, String? answer)> qa,
    required DateTime startedAt,
    required bool usedVoice,
  }) {
    final rnd = Random(qa.fold<int>(0, (h, e) => h + (e.$2?.length ?? 0)) + startedAt.second);
    final answered = qa.where((e) => e.$2 != null && e.$2!.trim().isNotEmpty).toList();

    final feedbacks = qa.map((e) {
      final a = e.$2;
      if (a == null || a.trim().isEmpty) {
        return AnswerFeedback(
          question: e.$1,
          answer: null,
          score: null,
          strength: '-',
          problem: '답변하지 않고 건너뛴 질문입니다.',
          improvedAnswer: _improved(config.type),
          reason: '질문 의도를 파악해 결론부터 짧게라도 답하면 평가와 연습에 도움이 됩니다.',
        );
      }
      // 같은 글자 반복·자음만 입력 등 의미 없는 답변은 길이와 상관없이 0점
      final invalid = AnswerCheck.problem(a);
      if (invalid != null) {
        return AnswerFeedback(
          question: e.$1,
          answer: a,
          score: 0,
          strength: '-',
          problem: invalid,
          improvedAnswer: _improved(config.type),
          reason: '질문에 맞는 실제 내용(결론, 근거가 되는 경험·사례)을 말해야 평가하고 개선 방향을 드릴 수 있어요.',
        );
      }
      final s = _answerScore(a, rnd);
      final short = a.trim().length < 40;
      return AnswerFeedback(
        question: e.$1,
        answer: a,
        score: s,
        strength: short ? '질문에 바로 답하려는 태도가 좋습니다.' : '경험을 바탕으로 답변을 구성했습니다.',
        problem: short ? '답변이 짧아 근거와 사례가 부족합니다.' : '결론이 마지막에 나와 핵심이 늦게 전달됩니다.',
        improvedAnswer: _improved(config.type),
        reason: short
            ? '결론 → 근거(사례, 수치) → 마무리 순서로 확장하면 구체성과 논리성이 올라갑니다.'
            : '결론을 먼저 말하고 근거를 이어 붙이면 듣는 사람이 핵심을 빠르게 이해합니다.',
      );
    }).toList();

    final scores = <Metric, int?>{};
    final low = <Metric>{};
    final meaningful = answered.where((e) => AnswerCheck.isMeaningful(e.$2)).length;
    if (meaningful == 0) {
      // 평가할 근거가 없으면 점수를 지어내지 않는다 (PRD: 평가 불가)
      for (final m in Metric.values) {
        scores[m] = null;
      }
    } else {
      final avg =
          feedbacks.where((f) => f.score != null).map((f) => f.score!).reduce((a, b) => a + b) / answered.length;
      for (final m in Metric.values) {
        scores[m] = (avg + rnd.nextInt(17) - 8).round().clamp(0, 100);
      }
      // 텍스트만으로 판단하기 어려운 음성 전달력은 낮은 신뢰도로 구분
      if (!usedVoice) low.add(Metric.delivery);
      // 답변 수가 적으면 창의성 평가 근거 부족
      if (answered.length < 2) low.add(Metric.creativity);
    }

    final valid = scores.values.whereType<int>().toList();
    final overall = valid.isEmpty ? null : (valid.reduce((a, b) => a + b) / valid.length).round();

    final sorted = scores.entries.where((e) => e.value != null).toList()..sort((a, b) => b.value!.compareTo(a.value!));

    return PracticeRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      config: config,
      startedAt: startedAt,
      endedAt: DateTime.now(),
      metricScores: scores,
      lowConfidence: low,
      overall: overall,
      summary: overall == null
          ? (answered.isEmpty
                ? '평가할 수 있는 답변이 없어 점수를 산출하지 못했습니다.'
                : '의미 있는 내용의 답변이 없어 평가할 수 없어요. 질문에 맞는 내용을 말하거나 입력해 보세요.')
          : overall >= 80
          ? '전반적으로 안정적이고 설득력 있는 답변이었습니다.'
          : overall >= 60
          ? '핵심은 전달되었지만 근거와 구조를 보완하면 더 좋아집니다.'
          : '답변의 구체성과 구조를 집중적으로 연습해 보세요.',
      strengths: sorted.isEmpty ? [] : sorted.take(2).map((e) => '${e.key.label}이(가) 돋보였습니다').toList(),
      weaknesses: sorted.isEmpty ? [] : sorted.reversed.take(2).map((e) => '${e.key.label} 보완 필요').toList(),
      firstToImprove: sorted.isEmpty
          ? '먼저 질문에 맞는 내용으로 짧게라도 답변해 보세요.'
          : '${sorted.last.key.label}: ${_tip(sorted.last.key)}',
      feedbacks: feedbacks,
    );
  }

  static String _tip(Metric m) => switch (m) {
    Metric.clarity => '첫 문장에 결론을 말하세요.',
    Metric.specificity => '수치나 실제 경험을 한 가지 이상 넣어 보세요.',
    Metric.logic => '결론 → 근거 → 예시 → 정리 순서로 말해 보세요.',
    Metric.delivery => '문장을 짧게 끊고 핵심 단어를 강조하세요.',
    Metric.creativity => '나만의 관점이나 다른 해결 방법을 덧붙여 보세요.',
    Metric.relevance => '질문의 의도를 한 번 더 확인하고 답하세요.',
  };

  static String _improved(PracticeType type) => switch (type) {
    PracticeType.interview => '저의 강점은 문제 해결력입니다. 이전 프로젝트에서 응답 지연 문제를 발견해 원인을 분석했고, 캐시를 도입해 응답 시간을 40% 단축했습니다. 이 경험을 살려 입사 후에도 서비스 품질 개선에 기여하겠습니다.',
    PracticeType.presentation =>
      '오늘 말씀드릴 핵심은 "작은 습관이 큰 변화를 만든다"입니다. 실제로 하루 10분 복습한 그룹은 한 달 뒤 기억률이 두 배 높았습니다. 여러분도 오늘부터 10분 복습을 시작해 보시길 제안합니다.',
    PracticeType.conversation => '오늘은 오랜만에 친구를 만나 카페에 다녀왔어요. 날씨가 좋아서 산책도 했는데 덕분에 기분이 많이 좋아졌어요. 혹시 요즘 자주 가시는 곳 있으세요?',
  };

  /// AI 없이 계산으로 만드는 성장 분석 (데모 모드, AI 실패 시 대체용)
  static GrowthInsight growthInsight(List<PracticeRecord> records) {
    List<String> top(Iterable<String> items) {
      final count = <String, int>{};
      for (final s in items) {
        count[s] = (count[s] ?? 0) + 1;
      }
      final sorted = count.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return sorted.take(3).map((e) => '${e.key} (${e.value}회)').toList();
    }

    final scored = records.where((r) => r.overall != null).toList();
    Metric? weakest;
    if (scored.isNotEmpty) {
      final avg = {
        for (final m in Metric.values)
          m: scored.map((r) => r.metricScores[m] ?? 0).reduce((a, b) => a + b) / scored.length,
      };
      weakest = (avg.entries.toList()..sort((a, b) => a.value.compareTo(b.value))).first.key;
    }
    final first = scored.isEmpty ? null : scored.first.overall;
    final last = scored.isEmpty ? null : scored.last.overall;

    return GrowthInsight(
      summary: first == null || last == null
          ? '평가된 연습 기록이 없어요.'
          : '총 ${scored.length}회 연습에서 종합 점수가 $first점 → $last점으로 '
                '${last >= first ? '${last - first}점 올랐어요' : '${first - last}점 내려갔어요'}.',
      recurringProblems: top(scored.expand((r) => r.weaknesses)),
      strengths: top(scored.expand((r) => r.strengths)),
      recommendations: weakest == null
          ? const []
          : [GrowthTip(title: '${weakest.label} 집중 연습', how: '${weakest.description}에 집중해 보세요. ${_tip(weakest)}')],
      focusMetric: weakest,
      byAi: false,
    );
  }

  /// 로그인 시 기록/성장 분석 화면 확인용 데모 데이터
  static List<PracticeRecord> demoRecords() {
    final rnd = Random(7);
    final now = DateTime.now();
    final topics = ['백엔드 개발자', '팀 프로젝트 소개', '취미 이야기', '마케팅 직무', '신제품 기획안', '여행'];
    return List.generate(6, (i) {
      final type = PracticeType.values[i % 3];
      final start = now.subtract(Duration(days: (6 - i) * 3, hours: rnd.nextInt(5)));
      final base = 55 + i * 5;
      final scores = {for (final m in Metric.values) m: (base + rnd.nextInt(15) - 7).clamp(0, 100)};
      final sorted = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      final overall = (scores.values.reduce((a, b) => a + b) / scores.length).round();
      final config = PracticeConfig(type: type, topic: topics[i]);
      return PracticeRecord(
        id: 'demo-$i',
        config: config,
        startedAt: start,
        endedAt: start.add(const Duration(minutes: 12)),
        metricScores: scores,
        lowConfidence: const {},
        overall: overall,
        summary: '데모 기록입니다.',
        strengths: sorted.take(2).map((e) => '${e.key.label}이(가) 돋보였습니다').toList(),
        weaknesses: sorted.reversed.take(2).map((e) => '${e.key.label} 보완 필요').toList(),
        firstToImprove: '${sorted.last.key.label}: ${_tip(sorted.last.key)}',
        feedbacks: [
          AnswerFeedback(
            question: question(config, 0, null),
            answer: sampleAnswer(type),
            score: overall,
            strength: '경험을 바탕으로 답변을 구성했습니다.',
            problem: '결론이 마지막에 나와 핵심이 늦게 전달됩니다.',
            improvedAnswer: _improved(type),
            reason: '결론을 먼저 말하고 근거를 이어 붙이면 핵심을 빠르게 이해합니다.',
          ),
        ],
      );
    });
  }
}

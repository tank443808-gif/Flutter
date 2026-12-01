import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';

/// AI 성장 분석. 기록이 부족하면 임의 분석 대신 데이터 부족 안내를 표시한다.
class GrowthScreen extends StatefulWidget {
  const GrowthScreen({super.key});

  @override
  State<GrowthScreen> createState() => _GrowthScreenState();
}

class _GrowthScreenState extends State<GrowthScreen> {
  static const _minRecords = 3;
  Metric _metric = Metric.clarity;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);

    Widget body;
    if (!app.isLoggedIn) {
      body = EmptyState(
        icon: Icons.lock_outline_rounded,
        message: '성장 분석은 로그인 후 이용할 수 있어요.',
        action: FilledButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
          child: const Text('로그인'),
        ),
      );
    } else {
      // 오래된 순 (그래프용), 평가 가능한 기록만
      final records = app.records.where((r) => r.overall != null).toList().reversed.toList();
      body = records.length < _minRecords
          ? EmptyState(
              icon: Icons.insights_rounded,
              message: '분석에 필요한 기록이 부족해요.\n최소 $_minRecords회 이상 연습하면 성장 분석을 볼 수 있어요.\n(현재 ${records.length}회)',
              action: FilledButton(onPressed: () => app.tab = 0, child: const Text('연습하러 가기')),
            )
          : _analysis(context, records);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('AI 성장 분석')),
      body: body,
    );
  }

  Widget _analysis(BuildContext context, List<PracticeRecord> records) {
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final labels = records.map((r) => '${r.startedAt.month}/${r.startedAt.day}').toList();
    final overall = records.map((r) => r.overall!).toList();
    final metricValues = records.map((r) => r.metricScores[_metric] ?? 0).toList();

    final diff = overall.last - overall.first;
    final avg = (overall.reduce((a, b) => a + b) / overall.length).round();
    final avgByMetric = {
      for (final m in Metric.values)
        m: records.map((r) => r.metricScores[m] ?? 0).reduce((a, b) => a + b) / records.length,
    };
    final sortedMetrics = avgByMetric.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    final weakest = sortedMetrics.first.key;
    final strongest = sortedMetrics.last.key;

    List<MapEntry<String, int>> top(Iterable<String> items) {
      final count = <String, int>{};
      for (final s in items) {
        count[s] = (count[s] ?? 0) + 1;
      }
      return (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).toList();
    }

    final problems = top(records.expand((r) => r.weaknesses));
    final strengths = top(records.expand((r) => r.strengths));

    // ── 요약 지표 ──
    Widget kpi(String label, String value, IconData icon, Color color, {String? sub}) => BrandCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          IconTile(icon: icon, color: color, size: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelMedium),
                const SizedBox(height: 2),
                Text(value, style: t.titleLarge),
                if (sub != null)
                  Text(
                    sub,
                    style: t.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final kpis = [
      kpi(
        '종합 점수 변화',
        '${overall.first} → ${overall.last}',
        diff >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
        diff >= 0 ? TalkColors.success : TalkColors.danger,
        sub: diff >= 0 ? '$diff점 상승' : '${-diff}점 하락',
      ),
      kpi('평균 점수', '$avg점', Icons.speed_rounded, TalkColors.primary, sub: '총 ${records.length}회 연습'),
      kpi(
        '가장 강한 항목',
        strongest.label,
        Icons.emoji_events_outlined,
        TalkColors.accent,
        sub: '평균 ${avgByMetric[strongest]!.round()}점',
      ),
    ];

    return PageBody(
      children: [
        if (wide)
          Row(
            children: [
              for (var i = 0; i < kpis.length; i++) ...[if (i > 0) const SizedBox(width: 16), Expanded(child: kpis[i])],
            ],
          )
        else
          for (final k in kpis) Padding(padding: const EdgeInsets.only(bottom: 12), child: k),
        const SizedBox(height: 16),
        SectionCard(
          title: '날짜별 종합 점수',
          icon: Icons.show_chart_rounded,
          child: SimpleLineChart(values: overall, labels: labels),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: '항목별 성장',
          icon: Icons.stacked_line_chart_rounded,
          trailing: Text(
            '평균 ${avgByMetric[_metric]!.round()}점',
            style: t.labelLarge?.copyWith(color: TalkColors.accent),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in Metric.values)
                    ChoiceChip(
                      label: Text(m.label),
                      selected: _metric == m,
                      onSelected: (_) => setState(() => _metric = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SimpleLineChart(values: metricValues, labels: labels, height: 170, color: TalkColors.accent),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _rankCard(context, '반복적으로 나타나는 강점', Icons.thumb_up_alt_rounded, TalkColors.success, strengths),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _rankCard(context, '자주 나타나는 답변 문제', Icons.warning_amber_rounded, TalkColors.warning, problems),
              ),
            ],
          )
        else ...[
          _rankCard(context, '반복적으로 나타나는 강점', Icons.thumb_up_alt_rounded, TalkColors.success, strengths),
          const SizedBox(height: 16),
          _rankCard(context, '자주 나타나는 답변 문제', Icons.warning_amber_rounded, TalkColors.warning, problems),
        ],
        const SizedBox(height: 16),
        BrandCard(
          color: TalkColors.accentSoft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(gradient: TalkColors.gradient, borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.auto_awesome, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI 추천 개선 방향', style: t.titleMedium?.copyWith(color: TalkColors.accent)),
                    const SizedBox(height: 6),
                    Text(
                      '최근 연습에서 평균 점수가 가장 낮은 항목은 "${weakest.label}"(${avgByMetric[weakest]!.round()}점)입니다. '
                      '${weakest.description}에 집중해 다음 연습을 진행해 보세요.',
                      style: const TextStyle(height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rankCard(BuildContext context, String title, IconData icon, Color color, List<MapEntry<String, int>> items) {
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon: icon, color: color, size: 32),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(items[i].key)),
                  Text('${items[i].value}회', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

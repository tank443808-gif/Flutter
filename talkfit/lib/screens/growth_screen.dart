import 'package:flutter/material.dart';

import '../ai/ai_coach.dart';
import '../app_state.dart';
import '../mock_ai.dart';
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
    final strongest = (avgByMetric.entries.toList()..sort((a, b) => a.value.compareTo(b.value))).last.key;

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
        _AiGrowthInsight(records: records),
      ],
    );
  }
}

/// AI 가 누적 기록을 읽고 만든 성장 분석 (반복되는 문제·강점·맞춤 개선 방향)
class _AiGrowthInsight extends StatefulWidget {
  const _AiGrowthInsight({required this.records});
  final List<PracticeRecord> records;

  @override
  State<_AiGrowthInsight> createState() => _AiGrowthInsightState();
}

class _AiGrowthInsightState extends State<_AiGrowthInsight> {
  /// 같은 기록 묶음은 다시 분석하지 않는다 (탭 이동 시 비용 절약)
  static final _cache = <String, GrowthInsight>{};

  Future<GrowthInsight>? _future;
  String? _key;
  String? _error;

  String get _recordsKey => widget.records.map((r) => r.id).join(',');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _AiGrowthInsight old) {
    super.didUpdateWidget(old);
    if (_recordsKey != _key) _load(); // 기록이 추가·삭제되면 다시 분석
  }

  void _load({bool force = false}) {
    final key = _recordsKey;
    _key = key;
    _error = null;
    final cached = _cache[key];
    if (cached != null && !force) {
      _future = Future.value(cached);
      return;
    }
    _future = AiCoach.instance.analyzeGrowth(widget.records).then((insight) => _cache[key] = insight).catchError((
      Object e,
    ) {
      // AI 실패 시 계산 결과로 대신 보여주고 오류를 안내
      _error = e.toString().replaceFirst('Exception: ', '');
      return MockAi.growthInsight(widget.records);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GrowthInsight>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done || !snap.hasData) {
          return const BrandCard(
            color: TalkColors.accentSoft,
            child: Row(
              children: [
                SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                SizedBox(width: 14),
                Expanded(child: Text('AI가 지금까지의 연습 기록을 분석하고 있어요…', style: TextStyle(height: 1.5))),
              ],
            ),
          );
        }
        return _content(context, snap.data!);
      },
    );
  }

  Widget _content(BuildContext context, GrowthInsight g) {
    final t = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 840;

    final problems = _listCard(
      context,
      '반복적으로 나타나는 답변 문제',
      Icons.warning_amber_rounded,
      TalkColors.warning,
      g.recurringProblems,
    );
    final strengths = _listCard(context, '반복적으로 나타나는 강점', Icons.thumb_up_alt_rounded, TalkColors.success, g.strengths);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── AI 요약 + 개선 방향 ──
        BrandCard(
          color: TalkColors.accentSoft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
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
                        Text(g.byAi ? '${g.providerLabel ?? 'AI'} 분석' : 'AI 미연결 · 점수 계산으로 만든 결과', style: t.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '다시 분석',
                    onPressed: () => setState(() => _load(force: true)),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TalkColors.warningSoft,
                    borderRadius: BorderRadius.circular(TalkRadius.button),
                  ),
                  child: Text(
                    'AI 분석에 실패해 점수 계산 결과를 보여드려요. $_error',
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                ),
              ],
              if (g.summary.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(g.summary, style: const TextStyle(height: 1.6, fontSize: 15)),
              ],
              if (g.focusMetric != null) ...[
                const SizedBox(height: 12),
                Pill(label: '집중할 항목: ${g.focusMetric!.label}', color: TalkColors.accent, icon: Icons.flag_rounded),
              ],
              for (var i = 0; i < g.recommendations.length; i++) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: TalkColors.card,
                    borderRadius: BorderRadius.circular(TalkRadius.button),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${g.recommendations[i].title}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(g.recommendations[i].how, style: const TextStyle(height: 1.55)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: strengths),
              const SizedBox(width: 16),
              Expanded(child: problems),
            ],
          )
        else ...[
          strengths,
          const SizedBox(height: 16),
          problems,
        ],
      ],
    );
  }

  Widget _listCard(BuildContext context, String title, IconData icon, Color color, List<String> items) {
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
          if (items.isEmpty) Text('뚜렷하게 반복된 항목이 없어요.', style: Theme.of(context).textTheme.bodySmall),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  Expanded(child: Text(items[i], style: const TextStyle(height: 1.5))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

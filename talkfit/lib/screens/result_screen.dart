import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'conversation_screen.dart';
import 'login_screen.dart';

/// AI 피드백 결과 화면 (연습 직후 / 기록 상세 공용)
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.record});
  final PracticeRecord record;

  Future<void> _loginAndSave(BuildContext context) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok == true && context.mounted) {
      AppScope.read(context).saveRecord(record);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('결과가 계정에 저장되었습니다.')));
    }
  }

  void _goTab(BuildContext context, int tab) {
    AppScope.read(context).tab = tab;
    Navigator.popUntil(context, (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final saved = app.isSaved(record.id);
    final r = record;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    return Scaffold(
      appBar: AppBar(title: Text('${r.config.type.label} 연습 결과')),
      body: PageBody(
        maxWidth: 960,
        children: [
          if (!r.evaluatedByAi) ...[const _DemoNotice(), const SizedBox(height: 16)],
          _Summary(record: r),
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _StrengthCard(record: r)),
                const SizedBox(width: 16),
                Expanded(child: _WeaknessCard(record: r)),
              ],
            )
          else ...[
            _StrengthCard(record: r),
            const SizedBox(height: 16),
            _WeaknessCard(record: r),
          ],
          const SizedBox(height: 16),
          _MetricGrid(record: r),
          const SizedBox(height: 28),
          Text('질문별 분석', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          for (var i = 0; i < r.feedbacks.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _FeedbackCard(index: i, fb: r.feedbacks[i]),
            ),
          if (r.feedbacks.isEmpty) const BrandCard(child: Text('답변한 질문이 없습니다.')),
          const SizedBox(height: 16),

          // ── 하단 액션 ──
          if (saved)
            BrandCard(
              color: TalkColors.successSoft,
              padding: const EdgeInsets.all(16),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: TalkColors.success),
                  SizedBox(width: 10),
                  Text('연습 기록에 저장되었습니다', style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            )
          else if (!app.isLoggedIn)
            BrandCard(
              color: TalkColors.primarySoft,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, color: TalkColors.primary),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('비회원 결과는 저장되지 않아요', style: TextStyle(fontWeight: FontWeight.w700)),
                            SizedBox(height: 2),
                            Text(
                              '로그인하면 이 결과를 저장하고 성장 분석에 반영할 수 있어요.',
                              style: TextStyle(color: TalkColors.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => _loginAndSave(context), child: const Text('로그인 후 저장')),
                ],
              ),
            )
          else
            FilledButton.icon(
              onPressed: () => app.saveRecord(r),
              icon: const Icon(Icons.save_outlined),
              label: const Text('결과 저장'),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => ConversationScreen(config: r.config)),
                ),
                icon: const Icon(Icons.replay_rounded),
                label: const Text('다시 연습하기'),
              ),
              OutlinedButton.icon(
                onPressed: () => _goTab(context, 1),
                icon: const Icon(Icons.history_rounded),
                label: const Text('연습 기록으로'),
              ),
              OutlinedButton.icon(
                onPressed: () => _goTab(context, 0),
                icon: const Icon(Icons.home_outlined),
                label: const Text('메인으로'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 상단: 종합 점수 강조 + 전체 평가
class _Summary extends StatelessWidget {
  const _Summary({required this.record});
  final PracticeRecord record;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final r = record;
    final wide = MediaQuery.sizeOf(context).width >= 600;

    final info = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            Pill(label: '${r.config.type.label} 연습', icon: r.config.type.icon),
            Pill(label: r.config.difficulty.label, color: TalkColors.textSecondary),
            r.evaluatedByAi
                ? const Pill(label: 'AI 분석 완료', color: TalkColors.accent, icon: Icons.auto_awesome)
                : const Pill(label: '데모 분석', color: TalkColors.warning, icon: Icons.science_outlined),
          ],
        ),
        const SizedBox(height: 12),
        Text(r.config.topicLabel, style: t.headlineSmall, textAlign: wide ? TextAlign.start : TextAlign.center),
        const SizedBox(height: 6),
        Text(
          r.summary,
          style: t.bodyMedium?.copyWith(fontSize: 15),
          textAlign: wide ? TextAlign.start : TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text('${formatDateTime(r.startedAt)} · 질문 ${r.config.questionCount}개', style: t.bodySmall),
      ],
    );

    return BrandCard(
      padding: const EdgeInsets.all(28),
      child: wide
          ? Row(
              children: [
                ScoreRing(score: r.overall, size: 148),
                const SizedBox(width: 32),
                Expanded(child: info),
              ],
            )
          : Column(
              children: [
                ScoreRing(score: r.overall, size: 140),
                const SizedBox(height: 20),
                info,
              ],
            ),
    );
  }
}

class _StrengthCard extends StatelessWidget {
  const _StrengthCard({required this.record});
  final PracticeRecord record;

  @override
  Widget build(BuildContext context) {
    return _PointCard(
      title: '주요 강점',
      icon: Icons.thumb_up_alt_rounded,
      color: TalkColors.success,
      items: record.strengths.isEmpty ? ['평가할 수 있는 답변이 부족해요.'] : record.strengths,
    );
  }
}

class _WeaknessCard extends StatelessWidget {
  const _WeaknessCard({required this.record});
  final PracticeRecord record;

  @override
  Widget build(BuildContext context) {
    return _PointCard(
      title: '가장 먼저 개선할 부분',
      icon: Icons.flag_rounded,
      color: TalkColors.warning,
      highlight: record.firstToImprove,
      items: record.weaknesses,
    );
  }
}

class _PointCard extends StatelessWidget {
  const _PointCard({required this.title, required this.icon, required this.color, required this.items, this.highlight});
  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon: icon, color: color, size: 32),
              const SizedBox(width: 10),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 14),
          if (highlight != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(TalkRadius.button),
              ),
              child: Text(highlight!, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.45)),
            ),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s, style: const TextStyle(height: 1.45))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 6개 평가 항목 카드
class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.record});
  final PracticeRecord record;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '항목별 점수',
      icon: Icons.analytics_outlined,
      child: LayoutBuilder(
        builder: (context, c) {
          final cols = c.maxWidth >= 640 ? 3 : (c.maxWidth >= 360 ? 2 : 1);
          const gap = 12.0;
          final w = (c.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final m in Metric.values)
                SizedBox(
                  width: w,
                  child: _MetricTile(record: record, metric: m),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.record, required this.metric});
  final PracticeRecord record;
  final Metric metric;

  @override
  Widget build(BuildContext context) {
    final score = record.metricScores[metric];
    final color = gradeColor(context, score);
    final low = record.lowConfidence.contains(metric);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: TalkColors.background, borderRadius: BorderRadius.circular(TalkRadius.button)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(metric.label, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (low)
                Tooltip(
                  message: metric == Metric.delivery
                      ? '텍스트 답변만으로는 음성 전달력을 판단하기 어려워 텍스트 기반으로 평가했습니다.'
                      : '평가 근거가 충분하지 않습니다.',
                  child: const Pill(label: '낮은 신뢰도', color: TalkColors.warning),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                score?.toString() ?? '-',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: color, height: 1),
              ),
              const SizedBox(width: 6),
              Text(
                score == null ? '평가 불가' : gradeLabel(score),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: (score ?? 0) / 100,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: color,
          ),
          const SizedBox(height: 8),
          Text(metric.description, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12)),
          if (record.metricEvidence[metric] case final ev?) ...[
            const SizedBox(height: 8),
            Text('근거: $ev', style: const TextStyle(fontSize: 12.5, color: TalkColors.text, height: 1.45)),
          ],
        ],
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.index, required this.fb});
  final int index;
  final AnswerFeedback fb;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    Widget block(String label, String text, {required IconData icon, required Color color, bool filled = true}) =>
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: filled ? color.withValues(alpha: 0.07) : TalkColors.card,
            border: Border.all(color: filled ? color.withValues(alpha: 0.18) : TalkColors.border),
            borderRadius: BorderRadius.circular(TalkRadius.button),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(text, style: const TextStyle(height: 1.55)),
            ],
          ),
        );

    return BrandCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 16),
        initiallyExpanded: index == 0,
        leading: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: TalkColors.primarySoft, borderRadius: BorderRadius.circular(10)),
          child: Text(
            'Q${index + 1}',
            style: const TextStyle(color: TalkColors.primary, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        title: Text(fb.question, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall),
        trailing: fb.skipped ? const Pill(label: '건너뜀', color: TalkColors.textSecondary) : ScoreBadge(score: fb.score),
        children: [
          block(
            '내 답변',
            fb.answer ?? '(답변 없음)',
            icon: Icons.person_outline_rounded,
            color: TalkColors.textSecondary,
            filled: false,
          ),
          if (!fb.skipped && fb.strength != '-')
            block('잘한 점', fb.strength, icon: Icons.check_circle_outline, color: TalkColors.success),
          block('문제점', fb.problem, icon: Icons.error_outline_rounded, color: TalkColors.warning),
          if (fb.improvedAnswer != '-')
            block('AI 개선 답변', fb.improvedAnswer, icon: Icons.auto_awesome, color: TalkColors.accent),
          block('개선 이유', fb.reason, icon: Icons.lightbulb_outline_rounded, color: TalkColors.primary),
        ],
      ),
    );
  }
}

/// 실제 AI 가 아닌 데모(임시) 평가일 때 안내
class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TalkColors.warningSoft,
        border: Border.all(color: TalkColors.warning.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(TalkRadius.card),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science_outlined, color: TalkColors.warning),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('데모 평가 결과예요', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text(
                  'AI가 연결되지 않아 실제 답변 내용을 분석하지 않은 임시 결과예요. '
                  'env.json 에 ANTHROPIC_API_KEY 를 넣고 앱을 다시 실행하면 Claude가 답변을 읽고 평가해요.',
                  style: TextStyle(fontSize: 13, height: 1.5, color: TalkColors.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

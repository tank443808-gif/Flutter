import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import 'login_screen.dart';
import 'result_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final t = Theme.of(context).textTheme;

    final cards = [for (final type in PracticeType.values) _PracticeCard(type: type)];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: wide ? const Text('대시보드') : const HomeLogoButton(logo: TalkLogo(size: 28)),
        actions: [
          if (app.isLoggedIn)
            PopupMenuButton<String>(
              tooltip: '프로필',
              offset: const Offset(0, 48),
              onSelected: (v) {
                if (v == 'logout') app.logout();
                if (v == 'settings') app.tab = 3;
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  enabled: false,
                  child: Text(
                    '${app.nickname}님',
                    style: const TextStyle(color: TalkColors.text, fontWeight: FontWeight.w700),
                  ),
                ),
                const PopupMenuItem(value: 'settings', child: Text('설정')),
                const PopupMenuItem(value: 'logout', child: Text('로그아웃')),
              ],
              child: Row(
                children: [
                  _Avatar(name: app.nickname!),
                  if (wide) ...[
                    const SizedBox(width: 8),
                    Text(app.nickname!, style: t.titleSmall),
                    const Icon(Icons.expand_more, color: TalkColors.textSecondary),
                  ],
                ],
              ),
            )
          else
            FilledButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
              child: const Text('로그인'),
            ),
          if (!wide) IconButton(tooltip: '설정', onPressed: () => app.tab = 3, icon: const Icon(Icons.settings_outlined)),
          const SizedBox(width: 16),
        ],
      ),
      body: PageBody(
        children: [
          _HeroBanner(nickname: app.nickname),
          const SizedBox(height: 28),
          Text('연습 시작하기', style: t.titleLarge),
          const SizedBox(height: 4),
          Text('연습할 상황을 선택하면 AI가 역할을 맡아 대화를 시작해요.', style: t.bodySmall),
          const SizedBox(height: 16),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 16),
                  Expanded(child: cards[i]),
                ],
              ],
            )
          else
            for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
          const SizedBox(height: 28),
          if (wide)
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: _RecentActivity()),
                SizedBox(width: 16),
                Expanded(flex: 2, child: _StatsAndGrowth()),
              ],
            )
          else ...[
            const _RecentActivity(),
            const SizedBox(height: 16),
            const _StatsAndGrowth(),
          ],
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});
  final String name;
  static const size = 36.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(gradient: TalkColors.gradient, shape: BoxShape.circle),
      child: Text(
        name.characters.first.toUpperCase(),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.42),
      ),
    );
  }
}

/// 상단 배너 (블루→퍼플 그라데이션은 이 배너에만 제한적으로 사용)
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.nickname});
  final String? nickname;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return Container(
      padding: EdgeInsets.all(wide ? 28 : 22),
      decoration: BoxDecoration(
        gradient: TalkColors.gradient,
        borderRadius: BorderRadius.circular(TalkRadius.card + 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'AI 커뮤니케이션 코치',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  nickname != null ? '$nickname님, 오늘도 연습해 볼까요?' : '어떤 상황을 연습해 볼까요?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: wide ? 24 : 20,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '${TalkLogo.slogan} AI와 실전처럼 대화하고 바로 피드백을 받아보세요.',
                  style: TextStyle(color: Color(0xE6FFFFFF), height: 1.5),
                ),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 24),
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.record_voice_over_rounded, color: Colors.white, size: 44),
            ),
          ],
        ],
      ),
    );
  }
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({required this.type});
  final PracticeType type;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return BrandCard(
      padding: const EdgeInsets.all(22),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SetupScreen(type: type))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(icon: type.icon, size: 48),
              const Spacer(),
              Pill(label: 'AI ${type.aiRole}', color: TalkColors.accent, icon: Icons.auto_awesome),
            ],
          ),
          const SizedBox(height: 18),
          Text('${type.label} 연습', style: t.titleLarge),
          const SizedBox(height: 6),
          Text(type.description, style: t.bodySmall?.copyWith(fontSize: 13.5)),
          const SizedBox(height: 18),
          const Row(
            children: [
              Text(
                '시작하기',
                style: TextStyle(color: TalkColors.primary, fontWeight: FontWeight.w700),
              ),
              SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded, size: 18, color: TalkColors.primary),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final recent = app.records.take(3).toList();

    return SectionCard(
      title: '최근 연습 기록',
      icon: Icons.history_rounded,
      trailing: recent.isEmpty ? null : TextButton(onPressed: () => app.tab = 1, child: const Text('전체 보기')),
      child: !app.isLoggedIn
          ? _Hint(
              message: '로그인하면 연습 기록이 저장되고 최근 활동을 볼 수 있어요.',
              action: OutlinedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: const Text('로그인'),
              ),
            )
          : recent.isEmpty
          ? const _Hint(message: '아직 연습 기록이 없어요. 위에서 연습을 시작해 보세요.')
          : Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[if (i > 0) const Divider(), _RecordRow(record: recent[i])],
              ],
            ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});
  final PracticeRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    return InkWell(
      borderRadius: BorderRadius.circular(TalkRadius.button),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(record: r))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconTile(icon: r.config.type.icon, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.config.topicLabel, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    '${r.config.type.label} · ${formatDate(r.startedAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            ScoreBadge(score: r.overall),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.message, this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: TalkColors.background, borderRadius: BorderRadius.circular(TalkRadius.button)),
      child: Row(
        children: [
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13.5))),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// 통계 요약 + AI 성장 분석 바로가기
class _StatsAndGrowth extends StatelessWidget {
  const _StatsAndGrowth();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final records = app.records.where((r) => r.overall != null).toList();
    final t = Theme.of(context).textTheme;
    final avg = records.isEmpty
        ? null
        : (records.map((r) => r.overall!).reduce((a, b) => a + b) / records.length).round();
    final best = records.isEmpty ? null : records.map((r) => r.overall!).reduce((a, b) => a > b ? a : b);

    Widget stat(String label, String value) => Expanded(
      child: Column(
        children: [
          Text(value, style: t.headlineSmall),
          const SizedBox(height: 2),
          Text(label, style: t.labelMedium),
        ],
      ),
    );

    return SectionCard(
      title: '나의 연습 현황',
      icon: Icons.bar_chart_rounded,
      child: Column(
        children: [
          Row(
            children: [
              stat('총 연습', '${records.length}회'),
              stat('평균 점수', avg?.toString() ?? '-'),
              stat('최고 점수', best?.toString() ?? '-'),
            ],
          ),
          const SizedBox(height: 18),
          Material(
            color: TalkColors.accentSoft,
            borderRadius: BorderRadius.circular(TalkRadius.button),
            child: InkWell(
              borderRadius: BorderRadius.circular(TalkRadius.button),
              onTap: () => app.tab = 2,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.insights_rounded, color: TalkColors.accent),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'AI 성장 분석 보기',
                        style: TextStyle(color: TalkColors.accent, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: TalkColors.accent, size: 18),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

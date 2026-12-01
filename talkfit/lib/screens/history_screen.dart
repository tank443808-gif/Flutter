import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'login_screen.dart';
import 'result_screen.dart';

enum ScoreFilter {
  all('전체 점수'),
  high('80점 이상'),
  mid('60~79점'),
  low('60점 미만');

  const ScoreFilter(this.label);
  final String label;

  bool test(int? s) => switch (this) {
    ScoreFilter.all => true,
    ScoreFilter.high => s != null && s >= 80,
    ScoreFilter.mid => s != null && s >= 60 && s < 80,
    ScoreFilter.low => s == null || s < 60,
  };
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  PracticeType? _type; // null = 전체
  ScoreFilter _score = ScoreFilter.all;
  DateTimeRange? _range;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _hasFilter => _search.text.isNotEmpty || _type != null || _score != ScoreFilter.all || _range != null;

  void _resetFilter() => setState(() {
    _search.clear();
    _type = null;
    _score = ScoreFilter.all;
    _range = null;
  });

  List<PracticeRecord> _filter(List<PracticeRecord> all) {
    final q = _search.text.trim();
    return all.where((r) {
      if (_type != null && r.config.type != _type) return false;
      if (!_score.test(r.overall)) return false;
      if (q.isNotEmpty && !r.config.topicLabel.contains(q)) return false;
      if (_range != null) {
        final d = DateUtils.dateOnly(r.startedAt);
        if (d.isBefore(_range!.start) || d.isAfter(_range!.end)) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<bool> _confirm(String title, String body) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: TalkColors.danger),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('삭제'),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// 같은 날짜끼리 묶기 (날짜별 목록)
  Map<String, List<PracticeRecord>> _groupByDate(List<PracticeRecord> list) {
    final map = <String, List<PracticeRecord>>{};
    for (final r in list) {
      map.putIfAbsent(formatDate(r.startedAt), () => []).add(r);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final t = Theme.of(context).textTheme;

    if (!app.isLoggedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('연습 기록')),
        body: EmptyState(
          icon: Icons.lock_outline_rounded,
          message: '연습 기록은 로그인 후 저장·조회할 수 있어요.',
          action: FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
            child: const Text('로그인'),
          ),
        ),
      );
    }

    final all = app.records;
    final list = _filter(all);
    final groups = _groupByDate(list);

    return Scaffold(
      appBar: AppBar(
        title: const Text('연습 기록'),
        actions: [
          if (all.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: TalkColors.danger),
              onPressed: () async {
                if (await _confirm('전체 기록 삭제', '모든 연습 기록(${all.length}개)을 삭제합니다.\n삭제한 기록은 성장 분석에서도 제외됩니다.')) {
                  app.clearRecords();
                }
              },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('전체 삭제'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: PageBody(
        maxWidth: 960,
        children: [
          // ── 검색 / 필터 ──
          BrandCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: '주제로 검색',
                    isDense: true,
                    fillColor: TalkColors.background,
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(onPressed: () => setState(_search.clear), icon: const Icon(Icons.clear_rounded)),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('전체'),
                      selected: _type == null,
                      onSelected: (_) => setState(() => _type = null),
                    ),
                    for (final p in PracticeType.values)
                      ChoiceChip(
                        avatar: Icon(
                          p.icon,
                          size: 16,
                          color: _type == p ? TalkColors.primary : TalkColors.textSecondary,
                        ),
                        label: Text(p.label),
                        selected: _type == p,
                        onSelected: (_) => setState(() => _type = p),
                      ),
                    Container(width: 1, height: 24, color: TalkColors.border),
                    PopupMenuButton<ScoreFilter>(
                      initialValue: _score,
                      onSelected: (v) => setState(() => _score = v),
                      itemBuilder: (_) => [
                        for (final f in ScoreFilter.values) PopupMenuItem(value: f, child: Text(f.label)),
                      ],
                      child: Chip(
                        avatar: const Icon(Icons.filter_list_rounded, size: 16, color: TalkColors.textSecondary),
                        label: Text(_score.label),
                        backgroundColor: _score == ScoreFilter.all ? TalkColors.card : TalkColors.primarySoft,
                      ),
                    ),
                    InputChip(
                      avatar: const Icon(Icons.calendar_today_rounded, size: 15, color: TalkColors.textSecondary),
                      label: Text(
                        _range == null ? '기간 선택' : '${formatDate(_range!.start)} ~ ${formatDate(_range!.end)}',
                      ),
                      backgroundColor: _range == null ? TalkColors.card : TalkColors.primarySoft,
                      onPressed: _pickRange,
                      onDeleted: _range == null ? null : () => setState(() => _range = null),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text('총 ${list.length}개', style: t.titleSmall),
              const Spacer(),
              if (_hasFilter) TextButton(onPressed: _resetFilter, child: const Text('필터 초기화')),
            ],
          ),
          const SizedBox(height: 8),

          // ── 목록 ──
          if (all.isEmpty)
            const EmptyState(icon: Icons.inbox_outlined, message: '저장된 연습 기록이 없어요.')
          else if (list.isEmpty)
            const EmptyState(icon: Icons.search_off_rounded, message: '조건에 맞는 기록이 없어요.')
          else
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8, left: 4),
                child: Text(g.key, style: t.labelLarge?.copyWith(color: TalkColors.textSecondary)),
              ),
              for (final r in g.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecordCard(
                    record: r,
                    onDelete: () async {
                      if (await _confirm('기록 삭제', '"${r.config.topicLabel}" 기록을 삭제할까요?')) {
                        app.deleteRecord(r.id);
                      }
                    },
                  ),
                ),
            ],
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, required this.onDelete});
  final PracticeRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final t = Theme.of(context).textTheme;
    final time = '${r.startedAt.hour.toString().padLeft(2, '0')}:${r.startedAt.minute.toString().padLeft(2, '0')}';
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(record: r))),
      child: Row(
        children: [
          IconTile(icon: r.config.type.icon, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.config.topicLabel, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Text('${r.config.type.label} · ${r.config.difficulty.label} · $time', style: t.bodySmall),
              ],
            ),
          ),
          ScoreBadge(score: r.overall),
          IconButton(tooltip: '삭제', icon: const Icon(Icons.delete_outline_rounded), onPressed: onDelete),
        ],
      ),
    );
  }
}

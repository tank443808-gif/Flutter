import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

String formatDate(DateTime d) => '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

String formatDateTime(DateTime d) =>
    '${formatDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// 색상만으로 구분하지 않도록 등급 텍스트를 함께 제공 (접근성)
String gradeLabel(int? score) {
  if (score == null) return '평가 불가';
  if (score >= 85) return '우수';
  if (score >= 70) return '양호';
  if (score >= 55) return '보통';
  return '노력 필요';
}

Color gradeColor(BuildContext context, int? score) {
  if (score == null) return TalkColors.textSecondary;
  if (score >= 85) return TalkColors.success;
  if (score >= 70) return TalkColors.primary;
  if (score >= 55) return TalkColors.warning;
  return TalkColors.danger;
}

/// 모든 화면 공통 본문 폭/여백
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 1080});
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: EdgeInsets.fromLTRB(wide ? 32 : 16, wide ? 28 : 16, wide ? 32 : 16, 32),
          children: children,
        ),
      ),
    );
  }
}

/// 흰색 + 둥근 모서리 + 매우 약한 그림자 카드
class BrandCard extends StatelessWidget {
  const BrandCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(TalkRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? TalkColors.card,
        borderRadius: radius,
        border: Border.all(color: TalkColors.border),
        boxShadow: TalkColors.shadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.trailing, this.icon, this.ai = false});
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  /// AI 기능 관련 섹션이면 퍼플 강조
  final bool ai;

  @override
  Widget build(BuildContext context) {
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                IconTile(icon: icon!, color: ai ? TalkColors.accent : TalkColors.primary, size: 32),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ?trailing,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// 연한 배경의 둥근 아이콘 타일
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.color = TalkColors.primary, this.size = 44});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// 작은 라벨 배지 (AI 역할, 상태 등)
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.color = TalkColors.primary, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// 점수 + 등급 배지
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.score});
  final int? score;

  @override
  Widget build(BuildContext context) {
    final color = gradeColor(context, score);
    return Container(
      constraints: const BoxConstraints(minWidth: 52),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            score?.toString() ?? '-',
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16, height: 1.1),
          ),
          Text(
            gradeLabel(score),
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// 종합 점수 강조용 원형 게이지 (블루 → 퍼플)
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 132});
  final int? score;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter((score ?? 0) / 100),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score?.toString() ?? '-',
                style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: TalkColors.text, height: 1),
              ),
              const SizedBox(height: 4),
              Text(
                score == null ? '평가 불가' : '/ 100 · ${gradeLabel(score)}',
                style: TextStyle(fontSize: size * 0.09, color: TalkColors.textSecondary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.08;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = TalkColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value.clamp(0, 1),
      false,
      Paint()
        ..shader = const SweepGradient(
          colors: [TalkColors.primary, TalkColors.accent, TalkColors.primary],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

/// 데이터가 없을 때의 안내
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.action});
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(icon: icon, size: 72),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: TalkColors.textSecondary, height: 1.6),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// 의존성 없이 그리는 꺾은선 그래프 (0~100)
class SimpleLineChart extends StatelessWidget {
  const SimpleLineChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 200,
    this.color = TalkColors.primary,
  });
  final List<int> values;
  final List<String> labels;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LinePainter(values: values, labels: labels, line: color),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.values, required this.labels, required this.line});

  final List<int> values;
  final List<String> labels;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0, bottom = 24.0, top = 10.0, right = 12.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    final gridPaint = Paint()
      ..color = TalkColors.border
      ..strokeWidth = 1;

    void label(String s, Offset o, {bool center = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: const TextStyle(fontSize: 11, color: TalkColors.textSecondary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center ? o - Offset(tp.width / 2, 0) : o - Offset(0, tp.height / 2));
    }

    for (final v in [0, 25, 50, 75, 100]) {
      final y = top + h * (1 - v / 100);
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
      if (v % 50 == 0) label('$v', Offset(0, y));
    }
    if (values.isEmpty) return;

    final dx = values.length == 1 ? 0.0 : w / (values.length - 1);
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(left + (values.length == 1 ? w / 2 : dx * i), top + h * (1 - values[i] / 100)),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }

    // 영역 채우기 (아래로 갈수록 투명)
    final area = Path.from(path)
      ..lineTo(pts.last.dx, top + h)
      ..lineTo(pts.first.dx, top + h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [line.withValues(alpha: 0.18), line.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, top, size.width, h)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(pts[i], 5, Paint()..color = Colors.white);
      canvas.drawCircle(
        pts[i],
        5,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      if (i < labels.length) label(labels[i], Offset(pts[i].dx, size.height - 16), center: true);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values || old.line != line;
}

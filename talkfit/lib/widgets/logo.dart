import 'package:flutter/material.dart';

import '../theme.dart';

/// TalkFit 로고: 말풍선 + 음성 파형 심볼, 워드마크, (선택) 슬로건
class TalkLogo extends StatelessWidget {
  const TalkLogo({super.key, this.size = 32, this.showWordmark = true, this.showSlogan = false});

  final double size;
  final bool showWordmark;
  final bool showSlogan;

  static const slogan = '말하는 능력도 훈련할 수 있다.';

  @override
  Widget build(BuildContext context) {
    final symbol = SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _SymbolPainter()),
    );
    if (!showWordmark) return symbol;

    final word = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Talk',
            style: TextStyle(color: TalkColors.text),
          ),
          TextSpan(
            text: 'Fit',
            style: TextStyle(color: TalkColors.primary),
          ),
        ],
      ),
      style: TextStyle(fontSize: size * 0.68, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.1),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        symbol,
        SizedBox(width: size * 0.3),
        showSlogan
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  word,
                  Text(
                    slogan,
                    style: TextStyle(fontSize: size * 0.3, color: TalkColors.textSecondary, height: 1.4),
                  ),
                ],
              )
            : word,
      ],
    );
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s, s * 0.82), Radius.circular(s * 0.28));
    final tail = Path()
      ..moveTo(s * 0.2, s * 0.7)
      ..lineTo(s * 0.14, s)
      ..lineTo(s * 0.46, s * 0.78)
      ..close();
    final bubble = Path()
      ..addRRect(body)
      ..addPath(tail, Offset.zero);

    canvas.drawPath(bubble, Paint()..shader = TalkColors.gradient.createShader(Offset.zero & size));

    // 음성 파형
    final bar = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.085;
    const heights = [0.18, 0.36, 0.5, 0.3, 0.16];
    final cy = s * 0.41;
    for (var i = 0; i < heights.length; i++) {
      final x = s * (0.26 + i * 0.12);
      final h = s * heights[i] / 2;
      canvas.drawLine(Offset(x, cy - h), Offset(x, cy + h), bar);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

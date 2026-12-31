import 'package:flutter/material.dart';

class CircularGauge extends StatelessWidget {
  final double percentage; // 0 to 100
  final double size;
  final double strokeWidth;
  final String? label;
  final Color? color;

  const CircularGauge({
    super.key,
    required this.percentage,
    this.size = 64,
    this.strokeWidth = 6,
    this.label,
    this.color,
  });

  Color _resolveColor(BuildContext context, double value) {
    if (color != null) return color!;
    if (value >= 75) return const Color(0xFF16A34A); // Safe >= 75%
    if (value >= 60) return const Color(0xFFF59E0B); // Warning
    return const Color(0xFFDC2626); // Low
  }

  @override
  Widget build(BuildContext context) {
    final double clamped = percentage.clamp(0.0, 100.0);
    final Color activeColor = _resolveColor(context, clamped);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: clamped / 100.0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double value, Widget? child) {
            return SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: value,
                    strokeWidth: strokeWidth,
                    strokeCap: StrokeCap.round,
                    backgroundColor: activeColor.withOpacity(0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(activeColor),
                  ),
                  Text(
                    '${(value * 100).round()}%',
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (label != null) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: size + 12,
            child: Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:tictactoe_client/config/theme.dart';

class CellWidget extends StatelessWidget {
  final int value; // 0=empty, 1=X, 2=O
  final bool isWinningCell;
  final bool isMyTurn;
  final VoidCallback? onTap;

  const CellWidget({
    super.key,
    required this.value,
    this.isWinningCell = false,
    this.isMyTurn = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = value == 0;
    final canTap = isEmpty && isMyTurn && onTap != null;

    return MouseRegion(
      cursor: canTap ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: canTap ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isWinningCell
                ? AppTheme.winColor.withValues(alpha: 0.2)
                : canTap
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: isEmpty
                  ? const SizedBox.shrink()
                  : _MarkPainter(
                      key: ValueKey(value),
                      mark: value,
                      isWinning: isWinningCell,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends StatelessWidget {
  final int mark;
  final bool isWinning;

  const _MarkPainter({
    super.key,
    required this.mark,
    this.isWinning = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isWinning
        ? AppTheme.winColor
        : mark == 1
            ? AppTheme.xColor
            : AppTheme.oColor;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.elasticOut,
      builder: (context, scale, child) {
        return Transform.scale(
          scale: scale,
          child: child,
        );
      },
      child: CustomPaint(
        size: const Size(48, 48),
        painter: mark == 1
            ? _XPainter(color: color)
            : _OPainter(color: color),
      ),
    );
  }
}

class _XPainter extends CustomPainter {
  final Color color;
  _XPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final padding = size.width * 0.15;
    canvas.drawLine(
      Offset(padding, padding),
      Offset(size.width - padding, size.height - padding),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - padding, padding),
      Offset(padding, size.height - padding),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OPainter extends CustomPainter {
  final Color color;
  _OPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;

    final padding = size.width * 0.15;
    canvas.drawOval(
      Rect.fromLTWH(padding, padding, size.width - padding * 2,
          size.height - padding * 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

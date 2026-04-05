import 'package:flutter/material.dart';

class TimerWidget extends StatelessWidget {
  final int remaining;
  final int total;

  const TimerWidget({
    super.key,
    required this.remaining,
    this.total = 30,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = (remaining / total).clamp(0.0, 1.0);
    final color = remaining <= 5
        ? Colors.redAccent
        : remaining <= 10
            ? Colors.amber
            : Colors.greenAccent;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.timer, color: color, size: 20),
        const SizedBox(width: 8),
        SizedBox(
          width: 120,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 8,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${remaining}s',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:tictactoe_client/widgets/cell_widget.dart';

class BoardWidget extends StatelessWidget {
  final List<int> board;
  final List<int>? winningLine;
  final bool isMyTurn;
  final ValueChanged<int>? onCellTap;

  const BoardWidget({
    super.key,
    required this.board,
    this.winningLine,
    this.isMyTurn = false,
    this.onCellTap,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
          ),
          itemCount: 9,
          itemBuilder: (context, index) {
            final isWinning = winningLine?.contains(index) ?? false;
            return CellWidget(
              value: board[index],
              isWinningCell: isWinning,
              isMyTurn: isMyTurn,
              onTap: onCellTap != null ? () => onCellTap!(index) : null,
            );
          },
        ),
      ),
    );
  }
}

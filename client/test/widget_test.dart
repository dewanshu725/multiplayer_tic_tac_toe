import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tictactoe_client/main.dart';

void main() {
  testWidgets('App renders splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: TicTacToeApp()),
    );

    expect(find.text('Tic-Tac-Toe'), findsOneWidget);
    expect(find.text('Multiplayer'), findsOneWidget);
  });
}

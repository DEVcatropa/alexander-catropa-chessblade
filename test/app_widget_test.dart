import 'package:alexander_catropa/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders the chessboard and game controls', (tester) async {
    await tester.pumpWidget(const AlexanderCatropaApp());

    expect(find.text('Chessblade'), findsOneWidget);
    expect(find.text('Campo de batalha'), findsOneWidget);
    expect(find.text('Contra a IA'), findsOneWidget);
    expect(find.text('Nova partida'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

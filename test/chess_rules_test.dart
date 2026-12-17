import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Chess newGame() => Chess.fromSetup(
    Setup.parseFen('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'),
  );

  test('starting position offers the standard 20 legal moves', () {
    final position = newGame();
    final moveCount = position.legalMoves.entries.fold<int>(
      0,
      (total, entry) => total + entry.value.size,
    );

    expect(moveCount, 20);
  });

  test('legal moves can reach checkmate and game-over state', () {
    Position<Chess> position = newGame();
    for (final uci in [
      'e2e4',
      'e7e5',
      'f1c4',
      'b8c6',
      'd1h5',
      'g8f6',
      'h5f7',
    ]) {
      position = position.play(Move.fromUci(uci)!);
    }

    expect(position.isCheckmate, isTrue);
    expect(position.isGameOver, isTrue);
  });
}

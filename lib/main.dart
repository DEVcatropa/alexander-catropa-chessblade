import 'dart:math' as math;

import 'package:dartchess_webok/dartchess_webok.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const AlexanderCatropaApp());
}

class AlexanderCatropaApp extends StatelessWidget {
  const AlexanderCatropaApp({super.key});

  static const _gold = Color(0xFFE6B75A);
  static const _ink = Color(0xFF111116);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Alexander Catropa: Chessblade',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _ink,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _gold,
          brightness: Brightness.dark,
          surface: const Color(0xFF1B1A20),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const ChessHomePage(),
    );
  }
}

enum PlayMode { computer, local }

class ChessHomePage extends StatefulWidget {
  const ChessHomePage({super.key});

  @override
  State<ChessHomePage> createState() => _ChessHomePageState();
}

class _ChessHomePageState extends State<ChessHomePage> {
  static const _gold = Color(0xFFE6B75A);
  static const _goldLight = Color(0xFFFFDA8A);
  static const _ink = Color(0xFF111116);
  static const _panel = Color(0xFF1B1A20);
  static const _boardLight = Color(0xFFE2CFA9);
  static const _boardDark = Color(0xFF625243);
  static const _initialFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  static const _taunts = <String>[
    'Meu peão pediu demissão depois de ver esse lance.',
    'Xeque! O rei pediu para falar com o gerente.',
    'Jogada ousada. A estratégia ainda está sendo localizada.',
    'Não foi erro: foi uma oferta de paz em formato de torre.',
    'Meu cavalo está fazendo uma reclamação formal.',
    'Essa defesa tem mais buracos que uma peneira medieval.',
    'Respeito sua coragem. Seu bispo, nem tanto.',
    'A torre saiu para tomar ar. Aproveite enquanto pode.',
    'Bonito lance! Vou fingir que não fiquei preocupado.',
    'O plano era secreto. Tão secreto que nem eu conheço.',
    'Sua rainha está passeando sem escolta. Que confiança!',
    'Foi um sacrifício brilhante ou um acidente? O júri está deliberando.',
    'Meu rei viu essa jogada e solicitou férias.',
    'Xeque-mate: o único feedback que não aceita recurso.',
    'Parabéns: você encontrou uma casa que meu cavalo não alcança.',
    'Se isso era uma armadilha, caí com elegância.',
  ];

  late Position<Chess> _position;
  final List<Position<Chess>> _undoPositions = [];
  final List<int> _undoMoveCounts = [];
  final List<String> _sanMoves = [];
  final math.Random _random = math.Random();

  PlayMode _mode = PlayMode.computer;
  int? _selectedSquare;
  Set<int> _legalTargets = {};
  int? _lastFrom;
  int? _lastTo;
  bool _thinking = false;
  int _gameGeneration = 0;
  int _tauntCode = 1;
  String _taunt = _taunts.first;

  @override
  void initState() {
    super.initState();
    _position = _newGame();
  }

  Position<Chess> _newGame() => Chess.fromSetup(Setup.parseFen(_initialFen));

  bool get _isAiTurn =>
      _mode == PlayMode.computer &&
      _position.turn == Side.black &&
      !_position.isGameOver;

  String get _turnText {
    if (_position.isCheckmate) {
      return _position.turn == Side.white
          ? 'Xeque-mate. As pretas venceram.'
          : 'Xeque-mate. As brancas venceram.';
    }
    if (_position.isStalemate || _position.isInsufficientMaterial) {
      return 'Empate. Até os reis precisam de descanso.';
    }
    if (_position.isGameOver) return 'Partida encerrada.';
    if (_thinking) return 'A IA está afiando a espada...';
    if (_position.isCheck) return 'Xeque! Proteja o seu rei.';
    final side = _position.turn == Side.white ? 'Brancas' : 'Pretas';
    return '$side jogam';
  }

  List<Move> _legalMoves(Position<Chess> position) {
    final result = <Move>[];
    for (final entry in position.legalMoves.entries) {
      for (final destination in entry.value.squares) {
        final piece = position.board.pieceAt(entry.key);
        final rank = destination ~/ 8;
        final promotion = piece?.role == Role.pawn && (rank == 0 || rank == 7)
            ? Role.queen
            : null;
        result.add(
          NormalMove(
            from: entry.key,
            to: destination,
            promotion: promotion,
          ),
        );
      }
    }
    return result;
  }

  int _evaluate(Position<Chess> position) {
    if (position.isCheckmate) {
      return position.turn == Side.white ? -100000 : 100000;
    }
    if (position.isStalemate || position.isInsufficientMaterial) return 0;

    const values = <Role, int>{
      Role.pawn: 100,
      Role.knight: 320,
      Role.bishop: 335,
      Role.rook: 500,
      Role.queen: 900,
      Role.king: 20000,
    };

    var score = 0;
    for (final entry in position.board.pieces) {
      final square = entry.$1;
      final piece = entry.$2;
      final base = values[piece.role] ?? 0;
      final file = square % 8;
      final rank = square ~/ 8;
      final centerBonus = 14 - ((file - 3).abs() + (rank - 3).abs()) * 3;
      final value = base + (piece.role == Role.king ? 0 : centerBonus);
      score += piece.color == Side.white ? value : -value;
    }
    return score;
  }

  int _search(Position<Chess> position, int depth, int alpha, int beta) {
    if (depth == 0 || position.isGameOver) return _evaluate(position);

    final maximizing = position.turn == Side.white;
    final moves = _legalMoves(position);
    if (maximizing) {
      var best = -100001;
      for (final move in moves) {
        final score = _search(position.play(move), depth - 1, alpha, beta);
        if (score > best) best = score;
        if (best > alpha) alpha = best;
        if (beta <= alpha) break;
      }
      return best;
    }

    var best = 100001;
    for (final move in moves) {
      final score = _search(position.play(move), depth - 1, alpha, beta);
      if (score < best) best = score;
      if (best < beta) beta = best;
      if (beta <= alpha) break;
    }
    return best;
  }

  Move? _bestMove(Position<Chess> position) {
    final moves = _legalMoves(position);
    if (moves.isEmpty) return null;

    var bestMove = moves.first;
    final maximizing = position.turn == Side.white;
    var bestScore = maximizing ? -100001 : 100001;
    var alpha = -100001;
    var beta = 100001;

    for (final move in moves) {
      final score = _search(position.play(move), 1, alpha, beta);
      if ((maximizing && score > bestScore) ||
          (!maximizing && score < bestScore)) {
        bestScore = score;
        bestMove = move;
      }
      if (maximizing) {
        if (bestScore > alpha) alpha = bestScore;
      } else {
        if (bestScore < beta) beta = bestScore;
      }
    }
    return bestMove;
  }

  void _commitMove(Move move) {
    final result = _position.makeSan(move);
    _undoPositions.add(_position);
    _undoMoveCounts.add(_sanMoves.length);
    _position = result.$1;
    _sanMoves.add(result.$2);
    if (move case NormalMove(:final from, :final to)) {
      _lastFrom = from;
      _lastTo = to;
    }
    _selectedSquare = null;
    _legalTargets = {};
  }

  Future<void> _playAiTurn() async {
    if (!_isAiTurn || _thinking) return;
    final generation = _gameGeneration;
    setState(() => _thinking = true);
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted || generation != _gameGeneration) return;

    final move = _bestMove(_position);
    if (!mounted || generation != _gameGeneration) return;
    setState(() {
      _thinking = false;
      if (move != null) _commitMove(move);
    });
  }

  void _onSquareTap(int square) {
    if (_thinking || _position.isGameOver || _isAiTurn) return;

    if (_selectedSquare != null && _legalTargets.contains(square)) {
      final move = NormalMove(
        from: _selectedSquare!,
        to: square,
        promotion: _isPromotion(_selectedSquare!, square) ? Role.queen : null,
      );
      if (_position.isLegal(move)) {
        setState(() => _commitMove(move));
        if (_isAiTurn) _playAiTurn();
      }
      return;
    }

    final piece = _position.board.pieceAt(square);
    if (piece != null && piece.color == _position.turn) {
      setState(() {
        _selectedSquare = square;
        _legalTargets =
            _position.legalMoves[square]?.squares.toSet() ?? <int>{};
      });
    } else {
      setState(() {
        _selectedSquare = null;
        _legalTargets = {};
      });
    }
  }

  bool _isPromotion(int from, int to) {
    final piece = _position.board.pieceAt(from);
    return piece?.role == Role.pawn && (to ~/ 8 == 0 || to ~/ 8 == 7);
  }

  void _startNewGame([PlayMode? mode]) {
    _gameGeneration++;
    setState(() {
      if (mode != null) _mode = mode;
      _position = _newGame();
      _undoPositions.clear();
      _undoMoveCounts.clear();
      _sanMoves.clear();
      _selectedSquare = null;
      _legalTargets = {};
      _lastFrom = null;
      _lastTo = null;
      _thinking = false;
    });
  }

  void _undoMove() {
    if (_undoPositions.isEmpty || _thinking) return;
    _gameGeneration++;
    setState(() {
      var count = _mode == PlayMode.computer &&
              _position.turn == Side.white &&
              _undoPositions.length > 1
          ? 2
          : 1;
      while (count-- > 0 && _undoPositions.isNotEmpty) {
        _position = _undoPositions.removeLast();
        final moveCount = _undoMoveCounts.removeLast();
        _sanMoves.removeRange(moveCount, _sanMoves.length);
      }
      _selectedSquare = null;
      _legalTargets = {};
      _thinking = false;
      _lastFrom = null;
      _lastTo = null;
    });
  }

  String _squareName(int square) {
    final file = String.fromCharCode('a'.codeUnitAt(0) + square % 8);
    return '$file${square ~/ 8 + 1}';
  }

  String get _pgn {
    final blackName = _mode == PlayMode.computer ? 'A IA' : 'Jogador 2';
    final moves = <String>[];
    for (var index = 0; index < _sanMoves.length; index += 2) {
      final moveNumber = index ~/ 2 + 1;
      final blackMove =
          index + 1 < _sanMoves.length ? ' ${_sanMoves[index + 1]}' : '';
      moves.add('$moveNumber. ${_sanMoves[index]}$blackMove');
    }
    final result = _position.isCheckmate
        ? (_position.turn == Side.white ? '0-1' : '1-0')
        : (_position.isGameOver ? '1/2-1/2' : '*');
    return '[Event "Alexander Catropa: Chessblade"]\n'
        '[White "Alexander"]\n'
        '[Black "$blackName"]\n'
        '[Result "$result"]\n\n'
        '${moves.join(' ')} $result';
  }

  String get _codedTaunt =>
      '⚔️ AC-${_tauntCode.toString().padLeft(3, '0')} | $_taunt';

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copiado. Pronto para enviar!')),
    );
  }

  void _newTaunt() {
    setState(() {
      _tauntCode = _random.nextInt(999) + 1;
      _taunt = _taunts[_random.nextInt(_taunts.length)];
    });
  }

  Future<void> _shareTaunt() async {
    final uri = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(_codedTaunt)}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      await _copyText(_codedTaunt, 'Frase');
    }
  }

  Future<void> _openChessCom() async {
    final opened = await launchUrl(
      Uri.parse('https://www.chess.com/play/online'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o Chess.com.')),
      );
    }
  }

  Widget _pieceGlyph(Piece piece) {
    final glyphs = piece.color == Side.white
        ? const {
            Role.pawn: '♙',
            Role.knight: '♘',
            Role.bishop: '♗',
            Role.rook: '♖',
            Role.queen: '♕',
            Role.king: '♔',
          }
        : const {
            Role.pawn: '♟',
            Role.knight: '♞',
            Role.bishop: '♝',
            Role.rook: '♜',
            Role.queen: '♛',
            Role.king: '♚',
          };
    final weapons = const {
      Role.pawn: '🗡️',
      Role.knight: '⚔️',
      Role.bishop: '🏹',
      Role.rook: '🛡️',
      Role.queen: '🏹',
      Role.king: '⚔️',
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth * 0.76;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Text(
              glyphs[piece.role] ?? '?',
              style: TextStyle(
                fontSize: size,
                height: 1,
                color: piece.color == Side.white
                    ? const Color(0xFFFFF3D7)
                    : const Color(0xFF20232A),
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.75),
                    blurRadius: 4,
                    offset: const Offset(1, 2),
                  ),
                  if (piece.color == Side.white)
                    const Shadow(color: _gold, blurRadius: 9),
                ],
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Text(
                weapons[piece.role] ?? '',
                style: TextStyle(
                  fontSize: constraints.maxWidth * 0.28,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 3),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBoard() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 64,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 8,
                ),
                itemBuilder: (context, index) {
                  final row = index ~/ 8;
                  final column = index % 8;
                  final square = (7 - row) * 8 + column;
                  final piece = _position.board.pieceAt(square);
                  final isLight = (row + column).isEven;
                  final isSelected = _selectedSquare == square;
                  final isTarget = _legalTargets.contains(square);
                  final isLastMove = _lastFrom == square || _lastTo == square;

                  return Semantics(
                    button: true,
                    label: '${_squareName(square)}'
                        '${piece == null ? '' : ', ${piece.role}'}',
                    child: GestureDetector(
                      onTap: () => _onSquareTap(square),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 110),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFC79635)
                                  : isLastMove
                                      ? const Color(0xFF9A8B45)
                                      : isLight
                                          ? _boardLight
                                          : _boardDark,
                              border: isSelected
                                  ? Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (piece != null)
                                  Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: _pieceGlyph(piece),
                                  ),
                                if (isTarget && piece == null)
                                  Container(
                                    width: constraints.maxWidth * 0.25,
                                    height: constraints.maxWidth * 0.25,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.24),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (isTarget && piece != null)
                                  Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: _goldLight,
                                        width: 3,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (column == 0)
                                  Positioned(
                                    top: 2,
                                    left: 3,
                                    child: Text(
                                      '${8 - row}',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            isLight ? _boardDark : _boardLight,
                                      ),
                                    ),
                                  ),
                                if (row == 7)
                                  Positioned(
                                    right: 3,
                                    bottom: 1,
                                    child: Text(
                                      String.fromCharCode(97 + column),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            isLight ? _boardDark : _boardLight,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playerBadge({
    required String name,
    required String subtitle,
    required bool active,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: active ? _gold.withValues(alpha: 0.12) : _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? _gold.withValues(alpha: 0.5) : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: active ? _gold : Colors.white12,
            foregroundColor: active ? _ink : Colors.white70,
            child: Icon(icon, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.58),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (active) const Icon(Icons.circle, size: 9, color: _goldLight),
        ],
      ),
    );
  }

  Widget _modeSelector() {
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          avatar: const Icon(Icons.smart_toy_outlined, size: 17),
          label: const Text('Contra a IA'),
          selected: _mode == PlayMode.computer,
          onSelected: (_) => _startNewGame(PlayMode.computer),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.people_alt_outlined, size: 17),
          label: const Text('2 jogadores'),
          selected: _mode == PlayMode.local,
          onSelected: (_) => _startNewGame(PlayMode.local),
        ),
      ],
    );
  }

  Widget _gameControls() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _undoPositions.isEmpty || _thinking ? null : _undoMove,
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Desfazer'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            onPressed: _thinking ? null : () => _startNewGame(),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Nova partida'),
          ),
        ),
      ],
    );
  }

  Widget _gamePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _modeSelector(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                _position.isCheck ? Icons.warning_amber_rounded : Icons.bolt,
                color: _position.isCheck ? Colors.orangeAccent : _gold,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _turnText,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _gameControls(),
        const SizedBox(height: 12),
        _moveHistoryCard(),
        const SizedBox(height: 12),
        _tauntCard(),
        const SizedBox(height: 12),
        _externalLinksCard(),
      ],
    );
  }

  Widget _moveHistoryCard() {
    final recent = _sanMoves.length > 12
        ? _sanMoves.sublist(_sanMoves.length - 12)
        : _sanMoves;
    final startAt = _sanMoves.length - recent.length;
    final rows = <String>[];
    for (var index = 0; index < recent.length; index += 2) {
      final number = (startAt + index) ~/ 2 + 1;
      final blackMove =
          index + 1 < recent.length ? '  ${recent[index + 1]}' : '';
      rows.add('$number.  ${recent[index]}$blackMove');
    }

    return _panelCard(
      title: 'Crônica da batalha',
      icon: Icons.history_rounded,
      trailing: TextButton(
        onPressed:
            _sanMoves.isEmpty ? null : () => _copyText(_pgn, 'PGN da partida'),
        child: const Text('Copiar PGN'),
      ),
      child: Text(
        rows.isEmpty
            ? 'A primeira jogada ainda está por vir.'
            : rows.join('   '),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.78),
          height: 1.6,
        ),
      ),
    );
  }

  Widget _tauntCard() {
    return _panelCard(
      title: 'Correio de guerra',
      icon: Icons.chat_bubble_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _gold.withValues(alpha: 0.22)),
            ),
            child: Text(
              _codedTaunt,
              style: const TextStyle(
                color: _goldLight,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _newTaunt,
                icon: const Icon(Icons.auto_awesome, size: 17),
                label: const Text('Outra frase'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _copyText(_codedTaunt, 'Frase'),
                icon: const Icon(Icons.content_copy_rounded, size: 17),
                label: const Text('Copiar'),
              ),
              OutlinedButton.icon(
                onPressed: _shareTaunt,
                icon: const Icon(Icons.share_rounded, size: 17),
                label: const Text('WhatsApp'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _externalLinksCard() {
    return _panelCard(
      title: 'Leve a batalha adiante',
      icon: Icons.open_in_new_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: _openChessCom,
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Abrir Chess.com'),
          ),
          const SizedBox(height: 8),
          Text(
            'O Chess.com abre com as peças oficiais. As armas e as frases '
            'personalizadas funcionam neste jogo; copie o PGN ou a mensagem '
            'para compartilhar.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelCard({
    required String title,
    required IconData icon,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: _gold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 11),
          child,
        ],
      ),
    );
  }

  Widget _boardCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.sports_martial_arts, color: _gold),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Campo de batalha',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
              Text(
                '${_position.ply ~/ 2 + 1}ª rodada',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _playerBadge(
            name: _mode == PlayMode.computer ? 'A IA Sarcástica' : 'Jogador 2',
            subtitle:
                'Pretas • ${_position.turn == Side.black ? 'na vez' : 'aguardando'}',
            active: _position.turn == Side.black && !_position.isGameOver,
            icon: _mode == PlayMode.computer
                ? Icons.smart_toy_outlined
                : Icons.person_outline,
          ),
          const SizedBox(height: 10),
          _buildBoard(),
          const SizedBox(height: 10),
          _playerBadge(
            name: 'Alexander',
            subtitle:
                'Brancas • ${_position.turn == Side.white ? 'na vez' : 'aguardando'}',
            active: _position.turn == Side.white && !_position.isGameOver,
            icon: Icons.shield_outlined,
          ),
          const SizedBox(height: 11),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Toque numa peça e depois numa casa marcada.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.52),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_goldLight, _gold],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.shield_rounded,
              color: _ink,
              size: 28,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ALEXANDER CATROPA',
                  style: TextStyle(
                    color: _goldLight,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'Chessblade',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: _gold.withValues(alpha: 0.25)),
            ),
            child: const Text(
              'BETA',
              style: TextStyle(
                color: _goldLight,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 940;
            return SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1220),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: constraints.maxWidth < 480 ? 14 : 24,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 7, child: _boardCard()),
                              const SizedBox(width: 18),
                              Expanded(flex: 5, child: _gamePanel()),
                            ],
                          )
                        else ...[
                          _boardCard(),
                          const SizedBox(height: 16),
                          _gamePanel(),
                        ],
                        const SizedBox(height: 18),
                        Text(
                          'Feito para partidas amistosas. As armas são apenas '
                          'visuais; as regras continuam sendo xadrez clássico.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.42),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

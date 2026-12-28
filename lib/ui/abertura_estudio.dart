// Vinheta do estúdio Dragon Ventura: dragão em pixel art desenhado em
// código, nome com glitch e "STUDIOS". 3 s; um toque pula.
//
// Versão Flutter da abertura do Surto (surto/scripts/abertura.gd, Godot).
// Arquivo independente: só depende do Flutter. Para usar em outro app,
// copie este arquivo e troque o `home:` do MaterialApp por
//   AberturaEstudio(proxima: (_) => const MinhaAbertura())
import 'dart:math' as math;

import 'package:flutter/material.dart';

class AberturaEstudio extends StatefulWidget {
  /// Tela que entra depois da vinheta (com fade).
  final WidgetBuilder proxima;
  const AberturaEstudio({required this.proxima, super.key});

  static const fundo = Color(0xFF0D1217);

  @override
  State<AberturaEstudio> createState() => _AberturaEstudioState();
}

class _AberturaEstudioState extends State<AberturaEstudio>
    with SingleTickerProviderStateMixin {
  static const _duracao = 3.0; // segundos
  late final AnimationController _c =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 3000),
        )
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) _sair();
        })
        ..forward();
  bool _saiu = false;

  void _sair() {
    if (_saiu || !mounted) return;
    _saiu = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (ctx, _, _) => widget.proxima(ctx),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 450),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AberturaEstudio.fundo,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _sair,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
            size: Size.infinite,
            painter: _PintorDragao(_c.value * _duracao, _duracao),
          ),
        ),
      ),
    );
  }
}

class _PintorDragao extends CustomPainter {
  final double t, duracao;
  _PintorDragao(this.t, this.duracao);

  static const _nome = 'DRAGON VENTURA';
  static const _subtitulo = 'S T U D I O S';

  // Cada letra é um pixel: # corpo, d sombra, s espinhos, h chifre, o olho,
  // n narina, w dentes, m boca, f fogo, y miolo do fogo.
  static const _dragao = [
    '..........h................',
    '.........hh....h...........',
    '........hh....hh...........',
    '.......########............',
    '......##########...........',
    '.....###o########..........',
    '....s##############........',
    '....s###############n......',
    '...s#################......',
    '...s#####wmwmwmwmw.........',
    '..s######mmmmmmmmm.fyyff...',
    '..s######mwmwmwmwm.ffyyyff.',
    '..s################.fyff...',
    '.s#######dddddddddd........',
    '.s########.................',
    's#########.................',
    '##########d................',
  ];
  static const _cores = {
    '#': Color(0xFFE64038),
    'd': Color(0xFF8C1A1F),
    'h': Color(0xFFF2D9B3),
    'o': Color(0xFFFFE633),
    'f': Color(0xFFFF801A),
    'y': Color(0xFFFFE64D),
    's': Color(0xFFFF9933),
    'n': Color(0xFF590D14),
    'w': Color(0xFFF7F2E6),
    'm': Color(0xFF40080F),
  };
  static const _vermelho = Color(0xFFE64038);

  /// Quando cada pixel nasce: ordem embaralhada, mas sempre a mesma
  /// (semente fixa, como no Godot).
  static final List<double> _nascimentos = () {
    final g = math.Random(2026);
    return [
      for (final linha in _dragao)
        for (var i = 0; i < linha.length; i++) g.nextDouble() * 0.7,
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const cols = 27, lins = 17;
    final px = math.min(w * 0.72 / cols, 18.0);
    final origem = Offset((w - cols * px) / 2, size.height * 0.40 - lins * px);
    final tinta = Paint();

    // 1) os pixels aparecem e crescem; o fogo entra depois e tremula
    var k = 0;
    for (var lin = 0; lin < lins; lin++) {
      final linha = _dragao[lin];
      for (var col = 0; col < linha.length; col++, k++) {
        final ch = linha[col];
        if (ch == '.') continue;
        final nasce = _nascimentos[k];
        if (t < nasce) continue;
        var cor = _cores[ch]!;
        if (ch == 'f' || ch == 'y') {
          if (t < 0.9) continue;
          cor = Color.lerp(
            cor,
            const Color(0xFFFF331A),
            0.5 + 0.5 * math.sin(t * 25 + col),
          )!;
        }
        final cresce = ((t - nasce) / 0.15).clamp(0.0, 1.0);
        final tam = px * cresce;
        final pos = origem + Offset(col * px, lin * px);
        canvas.drawRect(
          Rect.fromLTWH(
            pos.dx + (px - tam) / 2,
            pos.dy + (px - tam) / 2,
            tam,
            tam,
          ),
          tinta..color = cor,
        );
      }
    }

    // 2) nome com glitch: ciano e vermelho deslocados que se juntam no branco
    final fs = w * 0.085;
    final yNome = origem.dy + lins * px + px * 2.2;
    if (t > 0.8) {
      final a = ((t - 0.8) / 0.3).clamp(0.0, 1.0);
      var tremor = 0.0;
      if (t < 1.3 || t % 1.1 < 0.06) tremor = fs * 0.125 * math.sin(t * 90);
      _texto(
        canvas,
        _nome,
        w,
        yNome,
        fs,
        const Color(0xFF33CCFF),
        a * 0.8,
        dx: tremor + fs * 0.06,
        dy: fs * 0.05,
      );
      _texto(canvas, _nome, w, yNome, fs, _vermelho, a, dx: -tremor);
      _texto(canvas, _nome, w, yNome, fs, Colors.white, a * 0.9);
    }

    // 3) "S T U D I O S" entre dois traços
    if (t > 1.2) {
      final a2 = ((t - 1.2) / 0.4).clamp(0.0, 1.0);
      final fs2 = fs * 0.47;
      final y2 = yNome + fs * 1.45;
      final larg = _texto(
        canvas,
        _subtitulo,
        w,
        y2,
        fs2,
        const Color(0xFFBFD9E6),
        a2,
      );
      final meio = w / 2, yl = y2 + fs2 * 0.62;
      final traco = Paint()
        ..color = _vermelho.withValues(alpha: a2)
        ..strokeWidth = 2.5;
      final gap = larg / 2 + fs2 * 0.8, comp = fs2 * 3.2;
      canvas.drawLine(
        Offset(meio - gap - comp, yl),
        Offset(meio - gap, yl),
        traco,
      );
      canvas.drawLine(
        Offset(meio + gap, yl),
        Offset(meio + gap + comp, yl),
        traco,
      );
    }

    // 4) escurece no fim, para entrar a próxima tela
    if (t > duracao - 0.5) {
      final a = ((t - (duracao - 0.5)) / 0.5).clamp(0.0, 1.0);
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = AberturaEstudio.fundo.withValues(alpha: a),
      );
    }
  }

  /// Escreve centralizado e devolve a largura do texto.
  double _texto(
    Canvas c,
    String s,
    double largura,
    double y,
    double fs,
    Color cor,
    double alfa, {
    double dx = 0,
    double dy = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: fs,
          fontWeight: FontWeight.w900,
          letterSpacing: fs * 0.06,
          color: cor.withValues(alpha: alfa),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset((largura - tp.width) / 2 + dx, y + dy));
    return tp.width;
  }

  @override
  bool shouldRepaint(_PintorDragao old) => old.t != t;
}

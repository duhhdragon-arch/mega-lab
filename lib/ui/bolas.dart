import 'package:flutter/material.dart';

import 'formato.dart';

class Bolas extends StatelessWidget {
  final List<int> dezenas;
  final Set<int> destaque;
  final double tamanho;
  final WrapAlignment alinhamento;
  const Bolas(
    this.dezenas, {
    super.key,
    this.destaque = const {},
    this.tamanho = 44,
    this.alinhamento = WrapAlignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: tamanho < 40 ? 6 : 8,
      runSpacing: tamanho < 40 ? 6 : 8,
      alignment: alinhamento,
      children: [
        for (final n in dezenas)
          _bola(
            n,
            destaque.contains(n) ? cs.tertiary : cs.primary,
            destaque.contains(n) ? cs.onTertiary : cs.onPrimary,
            cs.shadow,
          ),
      ],
    );
  }

  /// Bola com volume: luz vindo de cima à esquerda (degradê radial) e uma
  /// sombra suave embaixo, como as bolas do globo do sorteio.
  Widget _bola(int n, Color cor, Color texto, Color sombra) {
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.9,
          colors: [
            Color.lerp(cor, Colors.white, 0.35)!,
            cor,
            Color.lerp(cor, Colors.black, 0.25)!,
          ],
          stops: const [0, 0.55, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: sombra.withValues(alpha: 0.35),
            blurRadius: tamanho * 0.12,
            offset: Offset(0, tamanho * 0.06),
          ),
        ],
      ),
      child: Text(
        dezena(n),
        style: TextStyle(
          color: texto,
          fontWeight: FontWeight.w800,
          fontSize: tamanho * 0.38,
        ),
      ),
    );
  }
}

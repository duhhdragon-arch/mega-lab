import 'package:flutter/material.dart';

import 'formato.dart';

class Bolas extends StatelessWidget {
  final List<int> dezenas;
  final Set<int> destaque;
  final double tamanho;
  const Bolas(
    this.dezenas, {
    super.key,
    this.destaque = const {},
    this.tamanho = 44,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final n in dezenas)
          Container(
            width: tamanho,
            height: tamanho,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: destaque.contains(n) ? cs.tertiary : cs.primary,
            ),
            child: Text(
              dezena(n),
              style: TextStyle(
                color: destaque.contains(n) ? cs.onTertiary : cs.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: tamanho * 0.38,
              ),
            ),
          ),
      ],
    );
  }
}

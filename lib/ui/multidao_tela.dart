import 'dart:math';

import 'package:flutter/material.dart';

import '../core/popularidade.dart';
import 'formato.dart';
import 'pecas.dart';

String _vezes(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')}×';

/// Mapa das 60 dezenas: quais o povo mais joga, medido com dados da Caixa.
class MultidaoTela extends StatefulWidget {
  const MultidaoTela({super.key});
  @override
  State<MultidaoTela> createState() => _MultidaoTelaState();
}

class _MultidaoTelaState extends State<MultidaoTela> {
  int? _sel;

  @override
  Widget build(BuildContext context) => TelaExtra(
    titulo: 'O que o povo joga',
    descricao: 'Mapa das 60 dezenas da Mega-Sena',
    principal: (context) => [_mapa(context)],
    lado: (_) => _textos,
    filhos: (context) => [_mapa(context), ..._textos],
  );

  static const _textos = [
    Quadro(
      titulo: 'Como dá para saber',
      icone: Icons.science_outlined,
      children: [Text(textoComoMede)],
    ),
    Quadro(
      titulo: 'O que isto não é',
      icone: Icons.info_outline,
      children: [
        Text(
          'Não é previsão. O globo não sabe o que o povo jogou: dezena '
          'esquecida sai tanto quanto dezena querida. A diferença só aparece '
          'para quem ganha, na hora de dividir.',
        ),
      ],
    ),
  ];

  Widget _mapa(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final ordem = [for (var n = 1; n <= 60; n++) n]
      ..sort((a, b) => pesosMega[b - 1].compareTo(pesosMega[a - 1]));
    String lista(Iterable<int> ns) =>
        (ns.toList()..sort()).map(dezena).join('  ');
    final sel = _sel;
    return Quadro(
      titulo: 'Quanto cada dezena é jogada',
      icone: Icons.grid_on,
      children: [
        Text(
          sel == null
              ? 'Toque numa dezena para ver o número.'
              : 'Dezena ${dezena(sel)}: ${_vezes(pesosMega[sel - 1])} a '
                    'média · ${ordem.indexOf(sel) + 1}ª mais jogada',
          style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        _Mapa(sel, (n) => setState(() => _sel = n)),
        const SizedBox(height: 12),
        const _Legenda(),
        const SizedBox(height: 12),
        LinhaValor('Mais jogadas', lista(ordem.take(10))),
        LinhaValor('Menos jogadas', lista(ordem.reversed.take(10))),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text('Ver em tabela', style: tt.bodyMedium),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final n in ordem)
                  Text('${dezena(n)}: ${_vezes(pesosMega[n - 1])}'),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Cor divergente: azul = pouca gente, cinza = na média, vermelho = muita.
/// A escala é logarítmica (0,5× e 2× ficam à mesma distância da média).
Color corDaMultidao(double peso, Brightness b) {
  final claro = b == Brightness.light;
  final meio = claro ? const Color(0xFFEFEFEF) : const Color(0xFF383838);
  final polo = peso < 1
      ? (claro ? const Color(0xFF257DE0) : const Color(0xFF338CED))
      : (claro ? const Color(0xFFEC4647) : const Color(0xFFEB6263));
  return Color.lerp(meio, polo, min(1, log(peso).abs() / log(_ponta)))!;
}

const _ponta = 1.5; // a cor cheia começa em 1,5× (ou 1/1,5 = 0,67×)

/// Preto ou branco, o que der mais contraste com o fundo.
Color tintaSobre(Color fundo) {
  final l = fundo.computeLuminance();
  return (l + 0.05) / 0.05 > 1.05 / (l + 0.05) ? Colors.black : Colors.white;
}

/// Mesmo desenho do volante: 10 por linha.
class _Mapa extends StatelessWidget {
  final int? sel;
  final ValueChanged<int> onTocar;
  const _Mapa(this.sel, this.onTocar);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      children: [
        for (var lin = 0; lin < 6; lin++)
          Row(
            children: [
              for (var n = lin * 10 + 1; n <= lin * 10 + 10; n++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label:
                        'Dezena $n, ${_vezes(pesosMega[n - 1])} a média '
                        'de apostas',
                    excludeSemantics: true,
                    child: Tooltip(
                      message: _vezes(pesosMega[n - 1]),
                      child: InkWell(
                        onTap: () => onTocar(n),
                        child: AspectRatio(
                          aspectRatio: ehMesa(context) ? 1.35 : 1,
                          child: _celula(n, t),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _celula(int n, ThemeData t) {
    final cor = corDaMultidao(pesosMega[n - 1], t.brightness);
    return Container(
      margin: const EdgeInsets.all(1),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(6),
        border: n == sel
            ? Border.all(color: t.colorScheme.onSurface, width: 2)
            : null,
      ),
      // Com letra grande, o número encolhe para caber na casa.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          dezena(n),
          style: TextStyle(
            color: tintaSobre(cor),
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tt = t.textTheme;
    return Column(
      children: [
        Container(
          height: 10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            gradient: LinearGradient(
              colors: [
                for (final p in const [1 / _ponta, 1.0, _ponta])
                  corDaMultidao(p, t.brightness),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text('pouca gente', style: tt.bodySmall)),
            Text('média', style: tt.bodySmall),
            Expanded(
              child: Text(
                'muita gente',
                style: tt.bodySmall,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Explicação para a tela, com os números da validação (docs/POPULARIDADE.md).
const textoComoMede =
    'A Caixa publica quanto arrecadou e quantas quadras pagou. Se todos '
    'jogassem ao acaso, seria 1 quadra a cada 2.332 apostas. Quando saem '
    'dezenas queridas, aparecem mais quadras; quando saem esquecidas, menos.\n\n'
    'Com 2.026 concursos (2009 a 2026) dá para separar o peso de cada '
    'dezena. Na sena, os sorteios de jogos mais queridos tiveram 1,8 vez os '
    'ganhadores que o acaso daria; os mais esquecidos, 0,6.';

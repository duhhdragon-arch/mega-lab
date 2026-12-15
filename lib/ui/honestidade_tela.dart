import 'dart:math';

import 'package:flutter/material.dart';

import '../core/caixa_api.dart';
import '../core/generator.dart';
import '../core/honestidade.dart';
import 'formato.dart';
import 'pecas.dart';

enum _Fonte {
  caixa('Caixa'),
  seguro('Seguro'),
  viciado('Viciado');

  final String nome;
  const _Fonte(this.nome);
}

String _umaCasa(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// "O sorteio é honesto?": qui-quadrado no histórico da Mega, comparado com
/// um gerador seguro e com um viciado de propósito.
class HonestidadeTela extends StatefulWidget {
  final CaixaApi? api; // para os testes
  const HonestidadeTela({super.key, this.api});
  @override
  State<HonestidadeTela> createState() => _HonestidadeTelaState();
}

class _HonestidadeTelaState extends State<HonestidadeTela> {
  late final _api = widget.api ?? CaixaApi();
  int? _quantidade = 1000; // null = todos
  var _fonte = _Fonte.caixa;
  Map<_Fonte, TesteFrequencia>? _testes;
  String? _progresso; // não nulo = baixando
  String? _erro;

  Future<void> _rodar() async {
    setState(() {
      _testes = null;
      _erro = null;
      _progresso = 'Consultando a Caixa…';
    });
    try {
      final cs = await _api.ultimos(
        _quantidade,
        progresso: (texto) {
          if (mounted) setState(() => _progresso = texto);
        },
        continuar: () => mounted,
      );
      if (!mounted) return;
      final r = Random.secure();
      setState(() {
        _fonte = _Fonte.caixa;
        _testes = {
          _Fonte.caixa: testarFrequencia([for (final c in cs) c.dezenas]),
          _Fonte.seguro: testarFrequencia([
            for (final _ in cs) sortear(6, rng: r),
          ]),
          _Fonte.viciado: testarFrequencia([
            for (final _ in cs) sortearComVies(r),
          ]),
        };
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _erro = e is FalhaCaixa
              ? e.mensagem
              : 'A Caixa mandou um resultado que não consegui ler.',
        );
      }
    } finally {
      if (mounted) setState(() => _progresso = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _testes?[_fonte];
    return TelaExtra(
      titulo: 'O sorteio é honesto?',
      filhos: (context) => [
        Quadro(
          children: [
            const Text(
              'Num sorteio honesto, cada dezena sai perto do mesmo número de '
              'vezes, mas nunca igualzinho. O teste qui-quadrado mede se a '
              'diferença cabe no acaso.',
            ),
            const SizedBox(height: 16),
            SegmentedButton<int?>(
              segments: const [
                ButtonSegment(value: 200, label: Text('200')),
                ButtonSegment(value: 1000, label: Text('1.000')),
                ButtonSegment(value: null, label: Text('Todos')),
              ],
              selected: {_quantidade},
              showSelectedIcon: false,
              onSelectionChanged: _progresso != null
                  ? null
                  : (s) => setState(() => _quantidade = s.first),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _progresso != null ? null : _rodar,
              icon: const Icon(Icons.science_outlined),
              label: const Text('Testar os concursos'),
            ),
            if (_progresso != null) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 4),
              Text(_progresso!, textAlign: TextAlign.center),
            ],
          ],
        ),
        if (_erro != null)
          Resposta(boa: false, titulo: 'Sem resultado', texto: _erro!),
        if (t != null) ...[
          SegmentedButton<_Fonte>(
            segments: [
              for (final f in _Fonte.values)
                ButtonSegment(value: f, label: Text(f.nome)),
            ],
            selected: {_fonte},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _fonte = s.first),
          ),
          const SizedBox(height: 16),
          ..._resultado(context, t),
        ],
      ],
    );
  }

  List<Widget> _resultado(BuildContext context, TesteFrequencia t) {
    final tt = Theme.of(context).textTheme;
    final origem = switch (_fonte) {
      _Fonte.caixa => 'Sorteios oficiais da Mega-Sena.',
      _Fonte.seguro => 'Simulado com Random.secure(), o gerador do app.',
      _Fonte.viciado =>
        'Simulado com um erro comum de programação: byte % 60. Como 256 não '
            'é múltiplo de 60, as dezenas de 1 a 16 saem mais.',
    };
    final (titulo, texto) = switch (t.veredito) {
      Veredito.compativel => (
        'Compatível com o acaso',
        'As diferenças cabem no que um sorteio honesto produz.',
      ),
      Veredito.estranho => (
        'Incomum, mas acontece',
        'Um sorteio honesto cai aqui em cerca de 1 a cada 20 testes. Sozinho, '
            'não prova nada.',
      ),
      Veredito.viciado => (
        'Não parece acaso',
        'Um sorteio honesto daria isso em menos de 1 a cada 1.000 testes.',
      ),
    };
    return [
      Resposta(
        boa: t.veredito != Veredito.viciado,
        titulo: titulo,
        texto: texto,
      ),
      Quadro(
        titulo: 'Quanto cada dezena saiu a mais ou a menos',
        children: [
          Text(
            '$origem ${inteiro(t.concursos)} concursos, '
            '${_umaCasa(t.esperado)} vezes esperadas por dezena.',
            style: tt.bodySmall,
          ),
          const SizedBox(height: 12),
          _GraficoDesvio(t, key: ValueKey(_fonte)),
          const SizedBox(height: 12),
          LinhaValor('Qui-quadrado (médio: ${t.graus})', _umaCasa(t.qui2)),
          LinhaValor(
            'Chance de o acaso dar isso ou mais',
            t.p < 0.0001 ? 'menos de 0,01%' : pct(t.p),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: Text('Ver em tabela', style: tt.bodyMedium),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final (i, v) in t.vezes.indexed)
                    Text('${dezena(i + 1)}: $v×'),
                ],
              ),
            ],
          ),
        ],
      ),
      const Quadro(
        titulo: 'Passar no teste não é ser seguro',
        icone: Icons.shield_outlined,
        children: [
          Text(
            'O teste vê só a frequência. O Mersenne Twister, da demonstração '
            'na aba Segurança, costuma passar nele, e mesmo assim dá para '
            'prever tudo o que vai sortear. Estatística boa é obrigatória, '
            'mas não basta: senha e chave pedem gerador criptográfico.\n\n'
            'Com 200 concursos, até o viciado pode passar: com pouco dado, '
            'vício pequeno se esconde no acaso.',
          ),
        ],
      ),
    ];
  }
}

/// Barras a partir do zero (o esperado), com a faixa normal sombreada.
/// Tocar, arrastar ou passar o mouse mostra os números da dezena.
class _GraficoDesvio extends StatefulWidget {
  final TesteFrequencia t;
  const _GraficoDesvio(this.t, {super.key});
  @override
  State<_GraficoDesvio> createState() => _GraficoDesvioState();
}

class _GraficoDesvioState extends State<_GraficoDesvio> {
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final tt = Theme.of(context).textTheme;
    final sel = _sel;
    final dif = sel == null ? 0.0 : t.vezes[sel] - t.esperado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          sel == null
              ? 'Toque numa barra para ver os números.'
              : 'Dezena ${dezena(sel + 1)}: ${t.vezes[sel]} vezes '
                    '(${dif >= 0 ? '+' : '−'}${_umaCasa(dif.abs())})',
          style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            void achar(Offset p) => setState(
              () => _sel = (p.dx / box.maxWidth * t.vezes.length).floor().clamp(
                0,
                t.vezes.length - 1,
              ),
            );
            return MouseRegion(
              onHover: (e) => achar(e.localPosition),
              child: GestureDetector(
                onTapDown: (d) => achar(d.localPosition),
                onHorizontalDragUpdate: (d) => achar(d.localPosition),
                child: CustomPaint(
                  size: Size(box.maxWidth, 180),
                  painter: _Barras(t, sel, Theme.of(context).colorScheme),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final n in const ['01', '15', '30', '45', '60'])
              Text(n, style: tt.bodySmall),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Faixa sombreada: onde ficam cerca de 95% das dezenas num sorteio '
          'honesto.',
          style: tt.bodySmall,
        ),
      ],
    );
  }
}

class _Barras extends CustomPainter {
  final TesteFrequencia t;
  final int? sel;
  final ColorScheme cs;
  _Barras(this.t, this.sel, this.cs);

  @override
  void paint(Canvas canvas, Size s) {
    final maior = t.vezes.fold(
      t.desvio * 3,
      (m, v) => max(m, (v - t.esperado).abs()),
    );
    final meio = s.height / 2;
    final escala = (meio - 2) / maior;
    final faixa = 2 * t.desvio * escala;
    canvas.drawRect(
      Rect.fromLTRB(0, meio - faixa, s.width, meio + faixa),
      Paint()..color = cs.onSurface.withValues(alpha: 0.07),
    );
    final passo = s.width / t.vezes.length;
    final vao = min(2.0, passo * 0.35);
    final raio = Radius.circular(min(4, (passo - vao) / 2));
    for (final (i, v) in t.vezes.indexed) {
      final h = (v - t.esperado) * escala;
      final r = Rect.fromLTRB(
        i * passo + vao / 2,
        h > 0 ? meio - h : meio,
        (i + 1) * passo - vao / 2,
        h > 0 ? meio : meio - h,
      );
      canvas.drawRRect(
        h > 0
            ? RRect.fromRectAndCorners(r, topLeft: raio, topRight: raio)
            : RRect.fromRectAndCorners(r, bottomLeft: raio, bottomRight: raio),
        Paint()
          ..color = sel == null || sel == i
              ? cs.primary
              : cs.primary.withValues(alpha: 0.45),
      );
    }
    canvas.drawLine(
      Offset(0, meio),
      Offset(s.width, meio),
      Paint()..color = cs.outline,
    );
  }

  @override
  bool shouldRepaint(_Barras o) => o.t != t || o.sel != sel || o.cs != cs;
}

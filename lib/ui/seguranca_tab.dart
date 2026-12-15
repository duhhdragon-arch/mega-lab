import 'dart:math';

import 'package:flutter/material.dart';

import '../core/generator.dart';
import '../core/mt19937.dart';
import 'bolas.dart';
import 'golpes_tela.dart';
import 'honestidade_tela.dart';
import 'pecas.dart';

/// Demonstração: por que o app usa Random.secure() e não um gerador comum.
class SegurancaTab extends StatefulWidget {
  const SegurancaTab({super.key});
  @override
  State<SegurancaTab> createState() => _SegurancaTabState();
}

class _SegurancaTabState extends State<SegurancaTab> {
  /// O gerador que a loteria imaginária usa.
  bool _seguro = false;
  List<List<int>> Function()? _sortear; // os próximos 3 sorteios dela
  List<List<int>>? _previstos;
  List<List<int>>? _reais;

  void _trocar(bool seguro) => setState(() {
    _seguro = seguro;
    _sortear = null;
    _previstos = _reais = null;
  });

  void _espionar() {
    final rng = Random.secure();
    final List<int> vistos;
    if (_seguro) {
      vistos = List.generate(624, (_) => rng.nextInt(1 << 32));
      _sortear = () => List.generate(3, (_) => sortear(6, rng: rng));
    } else {
      // Semente secreta: o espião NÃO conhece, só vê os 624 números.
      final vitima = MT19937(rng.nextInt(1 << 32));
      vistos = List.generate(624, (_) => vitima.next());
      _sortear = () => List.generate(3, (_) => dezenasDe(vitima, 6));
    }
    final clone = MT19937.clonar(vistos);
    setState(() {
      _previstos = List.generate(3, (_) => dezenasDe(clone, 6));
      _reais = null;
    });
  }

  void _fazerSorteios() => setState(() => _reais = _sortear!());

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Pagina(
      children: [
        Atalho(
          icone: Icons.phishing,
          titulo: 'Golpe ou verdade?',
          texto: 'Oito situações para treinar o olho contra golpes.',
          onTap: () => abrir<void>(context, const GolpesTela()),
        ),
        Atalho(
          icone: Icons.bar_chart,
          titulo: 'O sorteio é honesto?',
          texto: 'Teste estatístico nos concursos da Mega-Sena.',
          onTap: () => abrir<void>(context, const HonestidadeTela()),
        ),
        Quadro(
          titulo: 'Dá para adivinhar o próximo sorteio?',
          icone: Icons.visibility_outlined,
          children: [
            const Text(
              'Imagine uma loteria pela internet, em que um programa sorteia '
              'os números. Você é o espião: não conhece a senha do programa, '
              'só observa os números que ele já soltou. Será que consegue '
              'prever os próximos sorteios?',
            ),
            const SizedBox(height: 16),
            Text('O programa usa um gerador:', style: tt.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Comum')),
                ButtonSegment(value: true, label: Text('Seguro')),
              ],
              selected: {_seguro},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _trocar(s.first),
            ),
            const SizedBox(height: 16),
            if (_previstos == null)
              FilledButton.icon(
                onPressed: _espionar,
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('1. Espionar 624 números'),
              )
            else if (_reais == null)
              FilledButton.icon(
                onPressed: _fazerSorteios,
                icon: const Icon(Icons.casino_outlined),
                label: const Text('2. Fazer os sorteios'),
              )
            else
              OutlinedButton.icon(
                onPressed: () => _trocar(_seguro),
                icon: const Icon(Icons.replay),
                label: const Text('Recomeçar'),
              ),
            if (_previstos != null) ...[
              const SizedBox(height: 20),
              Text(
                _reais == null
                    ? 'Palpite do espião para os 3 próximos sorteios, que '
                          'ainda não aconteceram:'
                    : 'Palpite do espião e o que saiu de verdade (acertos em '
                          'dourado):',
              ),
              for (var i = 0; i < 3; i++) ...[
                const SizedBox(height: 16),
                Text(
                  'Sorteio ${i + 1} · palpite',
                  style: tt.labelLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Bolas(_previstos![i], tamanho: 34),
                if (_reais != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Saiu',
                    style: tt.labelLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Bolas(
                    _reais![i],
                    destaque: _previstos![i].toSet(),
                    tamanho: 34,
                  ),
                ],
              ],
            ],
            if (_reais != null) ...[
              const SizedBox(height: 20),
              Resposta(
                boa: !_acertouTudo,
                titulo: _acertouTudo
                    ? 'O espião acertou tudo'
                    : 'O espião não conseguiu prever',
                texto: _acertouTudo
                    ? 'O gerador comum (Mersenne Twister, o "random" do '
                          'Python) é uma conta. Com 624 resultados dá para '
                          'desfazer a conta e calcular todos os próximos. '
                          'Agora troque para "Seguro" e tente de novo.'
                    : 'O mesmo truque falhou: o que já saiu não ajuda a '
                          'calcular o que vem. Um ou outro número igual é '
                          'sorte. É este gerador que o Mega Lab usa para os '
                          'seus jogos.',
              ),
            ],
            Text(
              'A Mega-Sena de verdade sorteia bolas num globo, então este '
              'ataque não serve para ela. Serve para senhas, códigos por SMS e '
              'sites feitos com o gerador errado.',
              style: tt.bodySmall,
            ),
          ],
        ),
        const Quadro(
          titulo: 'Para aprender mais',
          icone: Icons.school_outlined,
          children: [
            Text(
              '• CWE-338: uso de gerador pseudoaleatório fraco\n'
              '• "Mersenne Twister state recovery" / untempering\n'
              '• Python: módulo secrets × random  ·  Dart: Random.secure()\n'
              '• Bolão: "commitment scheme" (commit-reveal) e SHA-256\n'
              '• OWASP Threat Modeling Cheat Sheet',
            ),
          ],
        ),
      ],
    );
  }

  bool get _acertouTudo => '$_reais' == '$_previstos';
}

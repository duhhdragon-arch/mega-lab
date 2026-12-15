import 'dart:math';

import 'package:flutter/material.dart';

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
  List<List<int>>? _reais;
  List<List<int>>? _previstos;

  void _atacar() {
    // A "casa de apostas" usa MT19937 com uma semente que o atacante NÃO conhece.
    final vitima = MT19937(Random.secure().nextInt(1 << 32));
    // O atacante só observa 624 números que o sistema gerou.
    final observados = List.generate(624, (_) => vitima.next());
    // ...e clona o gerador a partir deles.
    final clone = MT19937.clonar(observados);
    setState(() {
      _reais = List.generate(3, (_) => dezenasDe(vitima, 6));
      _previstos = List.generate(3, (_) => dezenasDe(clone, 6));
    });
  }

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
          titulo: 'Por que "aleatório comum" não serve',
          icone: Icons.bug_report_outlined,
          children: [
            const Text(
              'Geradores comuns, como o Mersenne Twister do random do Python, são '
              'rápidos e bons para jogos e simulações, mas são previsíveis: '
              'quem observa 624 saídas reconstrói o estado interno e prevê todas as próximas, '
              'sem saber a semente.\n\n'
              'Toque no botão: um gerador com semente secreta solta 624 números, '
              'o "atacante" clona o gerador e prevê os próximos jogos.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _atacar,
              icon: const Icon(Icons.bug_report_outlined),
              label: const Text('Rodar o ataque'),
            ),
            if (_reais != null) ...[
              const SizedBox(height: 16),
              for (var i = 0; i < 3; i++) ...[
                Text('Jogo ${i + 1}: gerado × previsto', style: tt.titleSmall),
                const SizedBox(height: 4),
                Bolas(_reais![i], tamanho: 32),
                const SizedBox(height: 4),
                Bolas(
                  _previstos![i],
                  destaque: _reais![i].toSet(),
                  tamanho: 32,
                ),
                const SizedBox(height: 12),
              ],
              Text(
                _listaIgual()
                    ? 'Previsão 100% correta. Por isso o Mega Lab usa Random.secure(), '
                          'que vem do gerador criptográfico do sistema operacional.'
                    : 'Previsão falhou (não deveria acontecer).',
                style: tt.titleSmall,
              ),
            ],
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

  bool _listaIgual() {
    for (var i = 0; i < 3; i++) {
      if (_reais![i].join() != _previstos![i].join()) return false;
    }
    return true;
  }
}

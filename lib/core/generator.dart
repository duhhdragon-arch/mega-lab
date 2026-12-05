import 'dart:math';

import 'loterias.dart';
import 'patterns.dart';

/// Gera [k] dezenas distintas de 1 a [Loteria.maior] (padrão: Mega, 1 a 60).
///
/// Usa Random.secure() (gerador criptográfico do sistema operacional) e um
/// Fisher-Yates parcial: cada dezena tem a mesma chance, sem viés.
/// O nextInt do Dart já faz rejeição internamente, então não há "viés de módulo".
List<int> sortear(int k, {Loteria loteria = megaSena, Random? rng}) {
  assert(k >= loteria.minMarcadas && k <= loteria.maxMarcadas);
  final r = rng ?? Random.secure();
  final total = loteria.maior;
  final pote = List<int>.generate(total, (i) => i + 1);
  for (var i = 0; i < k; i++) {
    final j = i + r.nextInt(total - i);
    final t = pote[i];
    pote[i] = pote[j];
    pote[j] = t;
  }
  return pote.sublist(0, k)..sort();
}

class JogoGerado {
  final Loteria loteria;
  final List<int> dezenas;
  final Analise analise;
  final int tentativas;
  const JogoGerado(this.loteria, this.dezenas, this.analise, this.tentativas);
}

/// Sorteia até achar um jogo sem padrões populares (se [filtrar]).
/// Descartar jogos não muda a chance de ganhar: só evita dividir o prêmio.
JogoGerado gerarJogo(
  int k, {
  Loteria loteria = megaSena,
  bool filtrar = true,
  List<int>? ultimoResultado,
  Random? rng,
}) {
  final r = rng ?? Random.secure();
  var tentativas = 0;
  while (true) {
    tentativas++;
    final d = sortear(k, loteria: loteria, rng: r);
    final a = analisar(d, loteria: loteria, ultimoResultado: ultimoResultado);
    if (!filtrar || a.limpo || tentativas >= 1000) {
      return JogoGerado(loteria, d, a, tentativas);
    }
  }
}

import 'dart:math';

import 'odds.dart';
import 'patterns.dart';

/// Gera [k] dezenas distintas de 1 a 60.
///
/// Usa Random.secure() (gerador criptográfico do sistema operacional) e um
/// Fisher-Yates parcial: cada dezena tem a mesma chance, sem viés.
/// O nextInt do Dart já faz rejeição internamente, então não há "viés de módulo".
List<int> sortear(int k, {Random? rng}) {
  assert(k >= minDezenas && k <= maxDezenas);
  final r = rng ?? Random.secure();
  final pote = List<int>.generate(totalDezenas, (i) => i + 1);
  for (var i = 0; i < k; i++) {
    final j = i + r.nextInt(totalDezenas - i);
    final t = pote[i];
    pote[i] = pote[j];
    pote[j] = t;
  }
  return pote.sublist(0, k)..sort();
}

class JogoGerado {
  final List<int> dezenas;
  final Analise analise;
  final int tentativas;
  const JogoGerado(this.dezenas, this.analise, this.tentativas);
}

/// Sorteia até achar um jogo sem padrões populares (se [filtrar]).
/// Descartar jogos não muda a chance de ganhar: só evita dividir o prêmio.
JogoGerado gerarJogo(
  int k, {
  bool filtrar = true,
  List<int>? ultimoResultado,
  Random? rng,
}) {
  final r = rng ?? Random.secure();
  var tentativas = 0;
  while (true) {
    tentativas++;
    final d = sortear(k, rng: r);
    final a = analisar(d, ultimoResultado: ultimoResultado);
    if (!filtrar || a.limpo || tentativas >= 1000) {
      return JogoGerado(d, a, tentativas);
    }
  }
}

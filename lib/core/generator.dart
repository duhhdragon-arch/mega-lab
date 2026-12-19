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

/// Dezenas que não cabem numa data (dia do mês vai até 31).
const limiteDatas = 31;

/// A loteria tem dezenas acima de 31? (Lotofácil vai só até 25.)
bool temDezenasAltas(Loteria l) => l.maior > limiteDatas;

/// Quantas dezenas acima de 31 o jogo precisa ter com a opção
/// "Mais números acima de 31": mais da metade (Mega com 6: pelo menos 4).
int minimoAltas(int k) => k ~/ 2 + 1;

/// Quantas dezenas do jogo passam de 31.
int contarAltas(List<int> d) => d.where((n) => n > limiteDatas).length;

/// Como [sortear], mas só aceita jogos com [minimoAltas] dezenas acima de 31.
///
/// Muita gente joga datas de aniversário, então as dezenas até 31 aparecem em
/// mais apostas. Sorteia de novo até o jogo ter mais da metade acima de 31
/// (na Mega com 6, cerca de 1 em cada 3 jogos já passa). Cada jogo que passa
/// continua com a mesma chance de qualquer outro: 1 em 50.063.860 na Mega.
/// Só muda com quantas pessoas você dividiria o prêmio se ganhar.
List<int> sortearMaisAltas(int k, {Loteria loteria = megaSena, Random? rng}) {
  assert(temDezenasAltas(loteria));
  final r = rng ?? Random.secure();
  final minimo = minimoAltas(k);
  while (true) {
    final d = sortear(k, loteria: loteria, rng: r);
    if (contarAltas(d) >= minimo) return d;
  }
}

class JogoGerado {
  final Loteria loteria;
  final List<int> dezenas;
  final Analise analise;
  final int tentativas;
  const JogoGerado(this.loteria, this.dezenas, this.analise, this.tentativas);
}

/// Sorteia até achar um jogo sem padrões populares (se [filtrar]).
/// Com [maisAltas], o jogo tem mais da metade das dezenas acima de 31
/// (ignorado onde não há dezenas acima de 31, como na Lotofácil).
/// Descartar jogos não muda a chance de ganhar: só evita dividir o prêmio.
JogoGerado gerarJogo(
  int k, {
  Loteria loteria = megaSena,
  bool filtrar = true,
  bool maisAltas = false,
  List<int>? ultimoResultado,
  Random? rng,
}) {
  final r = rng ?? Random.secure();
  final altas = maisAltas && temDezenasAltas(loteria);
  var tentativas = 0;
  while (true) {
    tentativas++;
    final d = altas
        ? sortearMaisAltas(k, loteria: loteria, rng: r)
        : sortear(k, loteria: loteria, rng: r);
    final a = analisar(d, loteria: loteria, ultimoResultado: ultimoResultado);
    if (!filtrar || a.limpo || tentativas >= 1000) {
      return JogoGerado(loteria, d, a, tentativas);
    }
  }
}

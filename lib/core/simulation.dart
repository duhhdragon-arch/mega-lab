import 'caixa_api.dart';
import 'odds.dart';

class Simulacao {
  final int concursos;
  final double gasto;
  final double ganho;
  final Map<int, int> premios; // faixa (6/5/4) → quantidade de prêmios
  final Concurso? melhor;
  final int melhorAcertos;
  const Simulacao(
    this.concursos,
    this.gasto,
    this.ganho,
    this.premios,
    this.melhor,
    this.melhorAcertos,
  );
  double get saldo => ganho - gasto;
}

/// Quanto o jogo [dezenas] teria gastado e ganhado em cada [concursos].
/// Se a faixa acertada não teve ganhador, a Caixa publica prêmio 0: nesse
/// caso o prêmio entra como 0 (seria preciso estimar o acumulado).
Simulacao simular(List<int> dezenas, List<Concurso> concursos) {
  final k = dezenas.length;
  final premios = {6: 0, 5: 0, 4: 0};
  var ganho = 0.0;
  Concurso? melhor;
  var melhorAcertos = -1;
  for (final c in concursos) {
    final acertou = c.dezenas.where(dezenas.contains).length;
    for (final faixa in const [6, 5, 4]) {
      final q = premiosNaFaixa(k, acertou, faixa);
      if (q > 0) {
        premios[faixa] = premios[faixa]! + q;
        ganho += q * (c.premio[faixa] ?? 0);
      }
    }
    if (acertou > melhorAcertos) {
      melhorAcertos = acertou;
      melhor = c;
    }
  }
  return Simulacao(
    concursos.length,
    preco(k) * concursos.length,
    ganho,
    premios,
    melhor,
    melhorAcertos,
  );
}

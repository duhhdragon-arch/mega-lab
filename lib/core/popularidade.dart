/// Quais dezenas da Mega o povo mais joga, medido com dados da Caixa.
///
/// A Caixa publica quanto arrecadou e quantas quadras pagou em cada concurso.
/// Se todos jogassem ao acaso, haveria sempre 1 quadra a cada 2.332 apostas.
/// Quando saem dezenas queridas, há mais; quando saem esquecidas, menos.
/// Uma regressão separa o efeito de cada dezena. Método e validação:
/// docs/POPULARIDADE.md; conta: tool/popularidade.py.
///
/// Isto mede GENTE, não bolas. A chance de um jogo sair é sempre a mesma; o
/// que muda é com quantos dividir o prêmio.
library;

import 'odds.dart' show comb;

// TABELA-INICIO (gerada por tool/popularidade.py com 2026 concursos, 1037 a 3099)
/// Peso de cada dezena, de 1 a 60. Jogo = produto dos pesos.
const pesosMega = <double>[
  0.996, 1.186, 1.299, 1.168, 1.394, 1.147, 1.359, 1.197, 1.231, 1.252, //
  1.136, 1.210, 1.422, 1.052, 1.034, 0.979, 1.244, 1.097, 1.185, 0.864, //
  0.929, 1.041, 1.155, 1.136, 1.075, 0.916, 1.140, 1.008, 0.951, 0.808, //
  0.814, 0.902, 1.149, 0.925, 0.952, 0.975, 0.968, 0.883, 0.843, 0.724, //
  0.750, 0.935, 0.885, 0.930, 0.935, 0.866, 0.899, 0.899, 0.881, 0.719, //
  0.833, 0.813, 0.872, 0.884, 0.859, 0.907, 0.899, 0.870, 0.843, 0.847, //
];

/// Popularidade dos jogos possíveis, de 5% em 5% (5% a 95%).
const cortesMega = <double>[
  0.500, 0.568, 0.621, 0.667, 0.710, 0.751, 0.792, 0.834, 0.876, 0.920, //
  0.967, 1.017, 1.072, 1.133, 1.203, 1.285, 1.390, 1.532, 1.772, //
];
// TABELA-FIM

/// Quantas vezes o jogo é apostado em relação à média de todos os jogos
/// possíveis (1 = na média). Aposta com mais dezenas = média dos jogos
/// simples contidos nela.
double vezesAMedia(List<int> jogo) {
  // e[k] = soma dos produtos dos pesos de todos os grupos de k dezenas.
  final e = List<double>.filled(7, 0)..[0] = 1;
  for (final n in jogo) {
    for (var k = 6; k > 0; k--) {
      e[k] += pesosMega[n - 1] * e[k - 1];
    }
  }
  return e[6] / comb(jogo.length, 6);
}

/// Posição na fila da popularidade: 12 = só 12% dos jogos possíveis são
/// menos jogados que este. [cortesMega] traz os valores de 5% em 5%.
int posicaoNaFila(double vezes) {
  if (vezes <= cortesMega.first) {
    return (5 * vezes / cortesMega.first).round();
  }
  for (var i = 1; i < cortesMega.length; i++) {
    if (vezes <= cortesMega[i]) {
      final a = cortesMega[i - 1], b = cortesMega[i];
      return (5 * (i + (vezes - a) / (b - a))).round();
    }
  }
  // Acima de 95%, a ponta é comprida: 100 a partir do dobro do último corte.
  final u = cortesMega.last;
  return (95 + 5 * (vezes - u) / u).clamp(95, 100).round();
}

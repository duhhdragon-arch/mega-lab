/// Regras e contas da Mega-Sena (vigentes em nov/2026).
library;

import 'dart:math' as math;

const int totalDezenas = 60;
const int dezenasSorteadas = 6;
const int minDezenas = 6;
const int maxDezenas = 20;
const double precoApostaSimples = 6.00;
const int sorteiosPorAno = 156; // terça, quinta e sábado

/// Combinação C(n, k), exata em int (os valores aqui cabem folgados em 64 bits).
int comb(int n, int k) {
  if (k < 0 || k > n) return 0;
  k = math.min(k, n - k);
  var r = 1;
  for (var i = 1; i <= k; i++) {
    r = r * (n - k + i) ~/ i; // sempre divisão exata
  }
  return r;
}

/// Total de combinações possíveis: 50.063.860.
final int totalCombinacoes = comb(totalDezenas, dezenasSorteadas);

/// Preço de uma aposta com [k] dezenas = preço simples × C(k, 6).
double preco(int k) => precoApostaSimples * comb(k, dezenasSorteadas);

/// Probabilidade de acertar exatamente [acertos] dos 6 sorteados marcando [k] dezenas.
/// Distribuição hipergeométrica: C(k, a) · C(60 − k, 6 − a) / C(60, 6).
double probAcertos(int k, int acertos) =>
    comb(k, acertos) *
    comb(totalDezenas - k, dezenasSorteadas - acertos) /
    totalCombinacoes;

/// "1 em X", arredondado como a Caixa publica.
int umEm(double p) => p == 0 ? 0 : (1 / p).round();

/// Quantos prêmios de [faixa] acertos (6, 5 ou 4) uma aposta de [k] dezenas
/// recebe quando [acertou] dezenas do sorteio estão entre as marcadas.
/// Ex.: 7 dezenas com 6 acertos = 1 sena + 6 quinas.
int premiosNaFaixa(int k, int acertou, int faixa) =>
    comb(acertou, faixa) * comb(k - acertou, dezenasSorteadas - faixa);

class Horizonte {
  final int anos;
  final int apostas;
  final double gasto;
  final double chanceSena;
  final double quinasEsperadas;
  final double quadrasEsperadas;
  const Horizonte(
    this.anos,
    this.apostas,
    this.gasto,
    this.chanceSena,
    this.quinasEsperadas,
    this.quadrasEsperadas,
  );
}

/// Jogar a mesma aposta de [k] dezenas em todos os sorteios por [anos].
Horizonte horizonte(int k, int anos) {
  final n = sorteiosPorAno * anos;
  final pSena = probAcertos(k, 6);
  return Horizonte(
    anos,
    n,
    preco(k) * n,
    1 - math.pow(1 - pSena, n).toDouble(),
    n * probAcertos(k, 5),
    n * probAcertos(k, 4),
  );
}

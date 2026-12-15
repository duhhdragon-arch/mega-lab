/// Teste qui-quadrado: as dezenas saem com a frequência que o acaso daria?
library;

import 'dart:math';

import 'loterias.dart';

class TesteFrequencia {
  final int concursos;
  final List<int> vezes; // vezes[i] = quantas vezes saiu a dezena i + 1
  final double esperado; // por dezena
  final double desvio; // desvio padrão da contagem de uma dezena
  final double qui2;
  final int graus;

  /// Chance de um sorteio honesto dar um desvio deste tamanho ou maior.
  final double p;
  const TesteFrequencia(
    this.concursos,
    this.vezes,
    this.esperado,
    this.desvio,
    this.qui2,
    this.graus,
    this.p,
  );

  Veredito get veredito => p < 0.001
      ? Veredito.viciado
      : p < 0.05
      ? Veredito.estranho
      : Veredito.compativel;
}

enum Veredito { compativel, estranho, viciado }

/// Testa [sorteios] de uma loteria.
///
/// Num mesmo concurso a dezena não repete (sorteio sem reposição), então as
/// contagens variam menos do que o qui-quadrado comum supõe. O fator
/// (N − 1) / (N − m) corrige isso; sem ele, o teste deixaria passar vícios.
TesteFrequencia testarFrequencia(
  List<List<int>> sorteios, {
  Loteria loteria = megaSena,
}) {
  if (sorteios.isEmpty) throw ArgumentError('Sem sorteios');
  final n = loteria.maior, m = loteria.sorteadas;
  final vezes = List.filled(n, 0);
  for (final s in sorteios) {
    for (final d in s) {
      vezes[d - 1]++;
    }
  }
  final esperado = sorteios.length * m / n;
  final soma = vezes.fold(
    0.0,
    (s, o) => s + (o - esperado) * (o - esperado) / esperado,
  );
  final qui2 = soma * (n - 1) / (n - m);
  return TesteFrequencia(
    sorteios.length,
    vezes,
    esperado,
    sqrt(esperado * (1 - m / n)),
    qui2,
    n - 1,
    caudaQui2(qui2, n - 1),
  );
}

/// P(X ≥ x) para o qui-quadrado com [graus] graus de liberdade: a função gama
/// incompleta regularizada Q(graus/2, x/2), por série ou fração contínua.
double caudaQui2(double x, int graus) {
  if (x <= 0) return 1;
  final a = graus / 2, z = x / 2;
  final frente = exp(-z + a * log(z) - _logGama(a));
  if (z < a + 1) {
    var termo = 1 / a, soma = termo;
    for (var i = 1; i < 1000; i++) {
      termo *= z / (a + i);
      soma += termo;
      if (termo < soma * 1e-15) break;
    }
    return (1 - soma * frente).clamp(0.0, 1.0);
  }
  // Fração contínua pelo método de Lentz.
  const minimo = 1e-300;
  var b = z + 1 - a, c = 1 / minimo, d = 1 / b, h = d;
  for (var i = 1; i < 1000; i++) {
    final an = -i * (i - a);
    b += 2;
    d = an * d + b;
    if (d.abs() < minimo) d = minimo;
    c = b + an / c;
    if (c.abs() < minimo) c = minimo;
    d = 1 / d;
    final delta = d * c;
    h *= delta;
    if ((delta - 1).abs() < 1e-15) break;
  }
  return (frente * h).clamp(0.0, 1.0);
}

/// ln Γ(x) para x > 0 (Lanczos).
double _logGama(double x) {
  const g = [
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7,
  ];
  if (x < 0.5) return log(pi / sin(pi * x)) - _logGama(1 - x);
  final y = x - 1;
  var s = 0.99999999999980993;
  for (var i = 0; i < g.length; i++) {
    s += g[i] / (y + i + 1);
  }
  final t = y + 7.5;
  return 0.5 * log(2 * pi) + (y + 0.5) * log(t) - t + log(s);
}

/// Gerador com um erro real e comum, o "viés de módulo": pega um byte
/// (0 a 255) e faz `% 60`. Como 256 não é múltiplo de 60, os restos 0 a 15
/// aparecem 5 vezes e os outros só 4: as dezenas 1 a 16 saem 25% mais.
/// O byte vem de um gerador criptográfico, e mesmo assim o resultado é torto.
List<int> sortearComVies(Random r) {
  final s = <int>{};
  while (s.length < 6) {
    s.add(r.nextInt(256) % 60 + 1);
  }
  return s.toList()..sort();
}

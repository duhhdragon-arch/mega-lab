/// Detecta padrões que muita gente joga. Jogo com padrão popular não tem menos
/// chance de sair, mas, se sair, o prêmio tende a ser dividido com mais gente.
library;

import 'dart:math';

import 'loterias.dart';
import 'popularidade.dart';

enum Padrao {
  datas('Só dezenas de 1 a 31 (datas)', 30),
  sequencia('Sequência de números seguidos', 20),
  progressao('Progressão aritmética', 25),
  linha('Muitas na mesma linha do volante', 15),
  coluna('Muitas na mesma coluna do volante', 15),
  multiplos5('Muitos múltiplos de 5', 10),
  paridade('Todas pares ou todas ímpares', 10),
  linhaCheia('Linhas ou colunas inteiras do volante', 15),
  desequilibrio('Pares e ímpares muito desequilibrados', 10),
  repeteUltimo('Repete o último resultado', 30);

  final String descricao;
  final int peso;
  const Padrao(this.descricao, this.peso);
}

class Analise {
  final Set<Padrao> padroes;

  /// 0 = jogo "esquisito" (pouca gente joga), 100 = jogo muito popular.
  /// Na Mega é medida com dados da Caixa; nas outras, estimada pelos padrões.
  final int popularidade;

  /// Vezes que o jogo é apostado em relação à média (só na Mega).
  final double? vezes;
  const Analise(this.padroes, this.popularidade, [this.vezes]);
  bool get limpo => padroes.isEmpty;
}

/// Volante em linhas de [colunas] números (Mega/Quina: 1–10, 11–20, …;
/// Lotofácil: 1–5, 6–10, …). O 10 fica na última coluna.
int linhaDe(int n, [int colunas = 10]) => (n - 1) ~/ colunas;
int colunaDe(int n, [int colunas = 10]) => (n - 1) % colunas;

int _maiorGrupo(Iterable<int> chaves) {
  final c = <int, int>{};
  for (final k in chaves) {
    c[k] = (c[k] ?? 0) + 1;
  }
  return c.values.fold(0, (a, b) => a > b ? a : b);
}

int _maiorSequencia(List<int> d) {
  var melhor = 1, atual = 1;
  for (var i = 1; i < d.length; i++) {
    atual = d[i] == d[i - 1] + 1 ? atual + 1 : 1;
    if (atual > melhor) melhor = atual;
  }
  return melhor;
}

bool _ehProgressao(List<int> d) {
  final passo = d[1] - d[0];
  for (var i = 2; i < d.length; i++) {
    if (d[i] - d[i - 1] != passo) return false;
  }
  return true;
}

/// Limites calibrados para a aposta simples; crescem com apostas maiores
/// para não marcar quase tudo como "padrão" só porque há mais números.
Analise analisar(
  List<int> dezenas, {
  Loteria loteria = megaSena,
  List<int>? ultimoResultado,
}) {
  final d = [...dezenas]..sort();
  if (loteria.id == lotofacil.id) {
    return _lotofacil(d, ultimoResultado);
  }
  final k = d.length;
  final c = loteria.colunas;
  final extra = (k - loteria.sorteadas) ~/ 2;
  final p = <Padrao>{};

  if (d.last <= 31) p.add(Padrao.datas);
  if (_maiorSequencia(d) >= 3 + extra) p.add(Padrao.sequencia);
  if (_ehProgressao(d)) p.add(Padrao.progressao);
  if (_maiorGrupo(d.map((n) => linhaDe(n, c))) >= 4 + extra) {
    p.add(Padrao.linha);
  }
  if (_maiorGrupo(d.map((n) => colunaDe(n, c))) >= 4 + extra) {
    p.add(Padrao.coluna);
  }
  if (d.where((n) => n % 5 == 0).length >= 4 + extra) p.add(Padrao.multiplos5);
  final pares = d.where((n) => n.isEven).length;
  if (pares == 0 || pares == k) p.add(Padrao.paridade);
  if (ultimoResultado != null &&
      d.where(ultimoResultado.contains).length >= loteria.sorteadas - 2) {
    p.add(Padrao.repeteUltimo);
  }

  if (loteria.id == megaSena.id) {
    // A medida vê dezena por dezena, não o desenho no volante: 10 20 30 40 50
    // 60 só tem dezena "esquecida" e mesmo assim muita gente joga. Por isso
    // jogo com padrão começa em 60.
    final vezes = vezesAMedia(d);
    final fila = posicaoNaFila(vezes);
    final desenho = p.fold<int>(60, (s, x) => s + x.peso);
    return Analise(p, p.isEmpty ? fila : min(100, max(fila, desenho)), vezes);
  }

  // Índice: pesos dos padrões + quanto o jogo "parece data" (dezenas ≤ 31).
  final fracDatas = d.where((n) => n <= 31).length / k;
  var score = p.fold<double>(0, (s, x) => s + x.peso);
  score += 30 * fracDatas;
  return Analise(p, score.clamp(0, 100).round());
}

/// Lotofácil: marca-se 15 de 25, então sequências, linhas cheias e muitas
/// dezenas do último resultado são normais. Os limites pegam só a ponta rara,
/// calibrados simulando 200 mil jogos aleatórios de 15 dezenas:
/// sequência ≥ 9 (~2,7%), 2+ linhas/colunas inteiras (~7,5%),
/// ≤ 4 ou ≥ 10 pares (~4,2%), 12+ do último resultado (~1,8%).
/// "Datas" e "múltiplos de 5" não fazem sentido com números de 1 a 25.
Analise _lotofacil(List<int> d, List<int>? ultimoResultado) {
  final extra = d.length - 15;
  final p = <Padrao>{};
  if (_maiorSequencia(d) >= 9 + extra) p.add(Padrao.sequencia);

  final linhas = <int, int>{}, colunas = <int, int>{};
  for (final n in d) {
    linhas.update(linhaDe(n, 5), (v) => v + 1, ifAbsent: () => 1);
    colunas.update(colunaDe(n, 5), (v) => v + 1, ifAbsent: () => 1);
  }
  final cheias = [
    ...linhas.values,
    ...colunas.values,
  ].where((v) => v == 5).length;
  if (cheias >= 2 + extra) p.add(Padrao.linhaCheia);

  final pares = d.where((n) => n.isEven).length;
  if (pares <= 4 + extra ~/ 2 || pares >= 10 + extra ~/ 2) {
    p.add(Padrao.desequilibrio);
  }
  if (ultimoResultado != null &&
      d.where(ultimoResultado.contains).length >= 12) {
    p.add(Padrao.repeteUltimo);
  }
  final score = p.fold<double>(0, (s, x) => s + x.peso) * 2;
  return Analise(p, score.clamp(0, 100).round());
}

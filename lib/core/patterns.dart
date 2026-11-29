/// Detecta padrões que muita gente joga. Jogo com padrão popular não tem menos
/// chance de sair, mas, se sair, o prêmio tende a ser dividido com mais gente.
library;

enum Padrao {
  datas('Só dezenas de 1 a 31 (datas)', 30),
  sequencia('Sequência de números seguidos', 20),
  progressao('Progressão aritmética', 25),
  linha('Muitas na mesma linha do volante', 15),
  coluna('Muitas na mesma coluna do volante', 15),
  multiplos5('Muitos múltiplos de 5', 10),
  paridade('Todas pares ou todas ímpares', 10),
  repeteUltimo('Repete o último resultado', 30);

  final String descricao;
  final int peso;
  const Padrao(this.descricao, this.peso);
}

class Analise {
  final Set<Padrao> padroes;

  /// 0 = jogo "esquisito" (pouca gente joga), 100 = jogo muito popular.
  final int popularidade;
  const Analise(this.padroes, this.popularidade);
  bool get limpo => padroes.isEmpty;
}

/// Volante: 6 linhas × 10 colunas (1–10, 11–20, …). O 10 fica na coluna 10.
int linhaDe(int n) => (n - 1) ~/ 10;
int colunaDe(int n) => (n - 1) % 10;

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

/// Limites calibrados para 6 dezenas; crescem com apostas maiores para não
/// marcar quase tudo como "padrão" só porque há mais números no jogo.
Analise analisar(List<int> dezenas, {List<int>? ultimoResultado}) {
  final d = [...dezenas]..sort();
  final k = d.length;
  final extra = (k - 6) ~/ 2;
  final p = <Padrao>{};

  if (d.last <= 31) p.add(Padrao.datas);
  if (_maiorSequencia(d) >= 3 + extra) p.add(Padrao.sequencia);
  if (_ehProgressao(d)) p.add(Padrao.progressao);
  if (_maiorGrupo(d.map(linhaDe)) >= 4 + extra) p.add(Padrao.linha);
  if (_maiorGrupo(d.map(colunaDe)) >= 4 + extra) p.add(Padrao.coluna);
  if (d.where((n) => n % 5 == 0).length >= 4 + extra) p.add(Padrao.multiplos5);
  final pares = d.where((n) => n.isEven).length;
  if (pares == 0 || pares == k) p.add(Padrao.paridade);
  if (ultimoResultado != null &&
      d.where(ultimoResultado.contains).length >= 4) {
    p.add(Padrao.repeteUltimo);
  }

  // Índice: pesos dos padrões + quanto o jogo "parece data" (dezenas ≤ 31).
  final fracDatas = d.where((n) => n <= 31).length / k;
  var score = p.fold<double>(0, (s, x) => s + x.peso);
  score += 30 * fracDatas;
  return Analise(p, score.clamp(0, 100).round());
}

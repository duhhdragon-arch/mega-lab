import 'dart:math';

import 'loterias.dart';
import 'patterns.dart';
import 'popularidade.dart';

/// Quantos números da sorte a pessoa pode fixar no jogo.
const maxFixos = 3;

/// Gera [k] dezenas distintas de 1 a [Loteria.maior] (padrão: Mega, 1 a 60).
/// As de [fixos] entram sempre; o resto é sorteado.
///
/// Usa Random.secure() (gerador criptográfico do sistema operacional) e um
/// Fisher-Yates parcial: cada dezena tem a mesma chance, sem viés.
/// O nextInt do Dart já faz rejeição internamente, então não há "viés de módulo".
List<int> sortear(
  int k, {
  Loteria loteria = megaSena,
  List<int> fixos = const [],
  Random? rng,
}) {
  assert(k >= loteria.minMarcadas && k <= loteria.maxMarcadas);
  assert(fixos.length <= k && fixos.every((n) => n >= 1 && n <= loteria.maior));
  final r = rng ?? Random.secure();
  final pote = [
    for (var n = 1; n <= loteria.maior; n++)
      if (!fixos.contains(n)) n,
  ];
  final faltam = k - fixos.length;
  for (var i = 0; i < faltam; i++) {
    final j = i + r.nextInt(pote.length - i);
    final t = pote[i];
    pote[i] = pote[j];
    pote[j] = t;
  }
  return [...fixos, ...pote.take(faltam)]..sort();
}

class JogoGerado {
  final Loteria loteria;
  final List<int> dezenas;
  final Analise analise;
  final int tentativas;
  const JogoGerado(this.loteria, this.dezenas, this.analise, this.tentativas);
}

/// Popularidade máxima aceita pelo filtro: o quarto menos jogado dos jogos
/// possíveis com [k] dezenas e esses [fixos]. Sai de uma amostra, e não de um
/// número fixo, para funcionar também com números da sorte populares (com 07
/// e 13 fixos, nenhum jogo chega ao quarto menos jogado de todos).
///
/// Sobra 1/4 dos 50 milhões de jogos: continua impossível de adivinhar.
/// Devolve null na Quina e na Lotofácil, que não têm popularidade medida.
double? tetoDeMultidao(
  int k, {
  Loteria loteria = megaSena,
  List<int> fixos = const [],
  Random? rng,
}) {
  if (loteria.id != megaSena.id) return null;
  final r = rng ?? Random.secure();
  final amostra = [
    for (var i = 0; i < 400; i++) vezesAMedia(sortear(k, fixos: fixos, rng: r)),
  ]..sort();
  return amostra[amostra.length ~/ 4];
}

/// Sorteia até achar um jogo sem padrões populares e, na Mega, fora da
/// multidão (se [filtrar]). Descartar jogos não muda a chance de ganhar: só
/// evita dividir o prêmio.
///
/// [teto] vem de [tetoDeMultidao]; quem gera vários jogos calcula uma vez só.
JogoGerado gerarJogo(
  int k, {
  Loteria loteria = megaSena,
  bool filtrar = true,
  List<int> fixos = const [],
  double? teto,
  List<int>? ultimoResultado,
  Random? rng,
}) {
  final r = rng ?? Random.secure();
  if (filtrar) {
    teto ??= tetoDeMultidao(k, loteria: loteria, fixos: fixos, rng: r);
  }
  JogoGerado? reserva;
  for (var tentativas = 1; ; tentativas++) {
    final d = sortear(k, loteria: loteria, fixos: fixos, rng: r);
    final a = analisar(d, loteria: loteria, ultimoResultado: ultimoResultado);
    final j = JogoGerado(loteria, d, a, tentativas);
    final vazio = teto == null || a.vezes! <= teto;
    if (!filtrar || (a.limpo && vazio)) return j;
    // Números da sorte podem já formar um padrão (10 11 12): nesse caso não
    // existe jogo limpo, e serve o menos popular que apareceu.
    if (reserva == null || a.popularidade < reserva.analise.popularidade) {
      reserva = j;
    }
    if (tentativas >= 300) return reserva;
  }
}

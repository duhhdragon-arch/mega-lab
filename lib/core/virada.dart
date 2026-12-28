/// Mega da Virada: datas do concurso e a conta da divisão do prêmio.
library;

import 'dart:math';

import 'loterias.dart';
import 'odds.dart' show totalCombinacoes;
import 'popularidade.dart';

/// Apostas simples da última Virada (concurso 2955, R$ 3,05 bilhões
/// arrecadados a R$ 6). É a melhor estimativa para a próxima.
const apostasUltimaVirada = 509e6;

/// Fim das apostas e hora do sorteio de cada edição, como a Caixa anunciou.
/// Mudam de um ano para o outro: edição fora da lista fica sem horário.
final _horarios = <int, ({DateTime prazo, DateTime sorteio})>{
  3100: (prazo: DateTime(2026, 12, 31, 22), sorteio: DateTime(2027, 1, 1, 11)),
};

bool ehVirada(Loteria l, Proximo p) =>
    l.id == megaSena.id &&
    ((p.data.month == 12 && p.data.day == 31) ||
        (p.data.month == 1 && p.data.day == 1));

DateTime? prazoVirada(Proximo p) => _horarios[p.numero]?.prazo;
DateTime? sorteioVirada(Proximo p) => _horarios[p.numero]?.sorteio;

/// "Faltam 3 dias para apostar". Conta em dias de calendário: às 23h da
/// véspera ainda falta 1 dia, e não "0 dias".
String? contagem(DateTime prazo, DateTime agora) {
  if (!agora.isBefore(prazo)) return null;
  final dias = DateTime.utc(
    prazo.year,
    prazo.month,
    prazo.day,
  ).difference(DateTime.utc(agora.year, agora.month, agora.day)).inDays;
  if (dias > 1) return 'Faltam $dias dias para apostar';
  if (dias == 1) return 'As apostas acabam amanhã';
  final min = prazo.difference(agora).inMinutes;
  if (min >= 120) return 'Último dia! Faltam ${min ~/ 60} horas';
  return 'Últimos $min minutos para apostar!';
}

/// O que acontece SE o jogo sair: com quantos outros ganhadores dividir.
class Divisao {
  /// Média de outros ganhadores.
  final double outros;

  /// Parte do prêmio que sobra, em média (0 a 1).
  final double parte;
  const Divisao._(this.outros, this.parte);

  /// Os outros ganhadores seguem uma Poisson de média λ. A sua parte é
  /// 1/(1+N), e a média disso tem fórmula fechada: (1 − e^−λ)/λ.
  factory Divisao(double vezesMedia, {double apostas = apostasUltimaVirada}) {
    final l = apostas / totalCombinacoes * vezesMedia;
    return Divisao._(l, l < 1e-9 ? 1 : (1 - exp(-l)) / l);
  }
}

/// Jogo típico de datas: a média de todos os jogos só com dezenas de 1 a 31.
final double vezesDatas = vezesAMedia([for (var n = 1; n <= 31; n++) n]);

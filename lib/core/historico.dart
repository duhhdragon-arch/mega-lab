/// Últimos jogos gerados na aba Gerar, por loteria.
library;

import 'dart:convert';

import 'loterias.dart';

const maxHistorico = 20;

/// Lê o histórico gravado. Aceita o formato antigo (uma lista só, da Mega)
/// e revalida cada jogo: arquivo corrompido ou mexido não quebra o app.
Map<String, List<List<int>>> lerHistorico(String? raw) {
  if (raw == null) return {};
  try {
    final v = jsonDecode(raw);
    final bruto = v is List
        ? {megaSena.id: v}
        : v is Map
        ? v.cast<String, dynamic>()
        : const <String, dynamic>{};
    final h = <String, List<List<int>>>{};
    bruto.forEach((id, jogos) {
      final l = loterias.where((x) => x.id == id).firstOrNull;
      if (l == null || jogos is! List) return;
      h[id] = [
        for (final j in jogos.take(maxHistorico))
          if (j is List && j.every((n) => n is int))
            ?validarJogo(l, j.cast<int>()),
      ];
    });
    return h;
  } catch (_) {
    return {};
  }
}

/// Põe [jogo] no topo da lista da loteria, sem repetir e com no máximo
/// [maxHistorico] jogos.
Map<String, List<List<int>>> comNovoJogo(
  Map<String, List<List<int>>> h,
  Loteria l,
  List<int> jogo,
) {
  final chave = jogo.join(',');
  return {
    ...h,
    l.id: [
      jogo,
      ...(h[l.id] ?? const []).where((j) => j.join(',') != chave),
    ].take(maxHistorico).toList(),
  };
}

/// Total de jogos guardados (para a tela "Apagar dados").
int totalHistorico(String? raw) =>
    lerHistorico(raw).values.fold(0, (s, l) => s + l.length);

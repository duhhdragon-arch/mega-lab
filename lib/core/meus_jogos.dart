import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'dados.dart';
import 'loterias.dart';

/// Jogos que a pessoa guardou para conferir, por loteria.
class MeusJogos {
  final Map<String, List<List<int>>> _porLoteria;
  MeusJogos._(this._porLoteria);

  List<List<int>> de(Loteria l) => _porLoteria[l.id] ?? const [];

  static Future<MeusJogos> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final mapa = <String, List<List<int>>>{};
    try {
      final raw = prefs.getString(chaveMeusJogos);
      if (raw != null) {
        (jsonDecode(raw) as Map<String, dynamic>).forEach((id, jogos) {
          final l = loterias.where((x) => x.id == id).firstOrNull;
          if (l == null) return;
          // Revalida o que vem do disco: arquivo mexido não quebra o app.
          mapa[id] = [
            for (final j in jogos as List)
              ?validarJogo(l, (j as List).cast<int>()),
          ];
        });
      }
    } catch (_) {
      // dado corrompido: começa vazio
    }
    return MeusJogos._(mapa);
  }

  Future<void> _salvar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveMeusJogos, jsonEncode(_porLoteria));
  }

  /// Adiciona sem repetir. Devolve quantos eram novos.
  Future<int> adicionar(Loteria l, List<List<int>> jogos) async {
    final lista = [...de(l)];
    var novos = 0;
    for (final j in jogos) {
      if (!lista.any((x) => x.join(',') == j.join(','))) {
        lista.add(j);
        novos++;
      }
    }
    _porLoteria[l.id] = lista;
    await _salvar();
    return novos;
  }

  Future<void> trocar(Loteria l, int i, List<int> jogo) async {
    _porLoteria[l.id] = [...de(l)]..[i] = jogo;
    await _salvar();
  }

  Future<void> remover(Loteria l, int i) async {
    _porLoteria[l.id] = [...de(l)]..removeAt(i);
    await _salvar();
  }

  Future<void> limpar(Loteria l) async {
    _porLoteria.remove(l.id);
    await _salvar();
  }

  int get total => _porLoteria.values.fold(0, (s, l) => s + l.length);
}

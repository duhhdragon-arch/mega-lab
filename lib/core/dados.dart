import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'historico.dart';

/// Chaves que o app grava no aparelho (SharedPreferences).
const chaveHistorico = 'historico_v1';
const chaveCacheConcursos = 'cache_concursos_v1';
const chaveMeusJogos = 'meus_jogos_v1';
const chaveBoloes = 'boloes_v1';
const chaveLetraGrande = 'letra_grande_v1';

/// Resumo do que está guardado, para mostrar antes de apagar.
class DadosLocais {
  final int jogos;
  final int concursos;
  final int conferir;
  final int boloes;
  const DadosLocais(
    this.jogos,
    this.concursos, [
    this.conferir = 0,
    this.boloes = 0,
  ]);
  bool get vazio =>
      jogos == 0 && concursos == 0 && conferir == 0 && boloes == 0;
}

int _tamanhoLista(String? raw) {
  if (raw == null) return 0;
  try {
    final v = jsonDecode(raw);
    return v is List ? v.length : 0;
  } catch (_) {
    return 0; // dado corrompido: conta como vazio (e o apagar resolve)
  }
}

int _jogosGuardados(String? raw) {
  if (raw == null) return 0;
  try {
    final v = jsonDecode(raw);
    if (v is! Map) return 0;
    return v.values.fold<int>(0, (s, l) => s + (l is List ? l.length : 0));
  } catch (_) {
    return 0;
  }
}

Future<DadosLocais> lerDadosLocais() async {
  final prefs = await SharedPreferences.getInstance();
  return DadosLocais(
    totalHistorico(prefs.getString(chaveHistorico)),
    _tamanhoLista(prefs.getString(chaveCacheConcursos)),
    _jogosGuardados(prefs.getString(chaveMeusJogos)),
    _tamanhoLista(prefs.getString(chaveBoloes)),
  );
}

/// Apaga tudo o que o app guardou. Usa clear() para cobrir também chaves
/// de versões futuras: o SharedPreferences é só deste app.
Future<void> apagarDadosLocais() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
}

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Chaves que o app grava no aparelho (SharedPreferences).
const chaveHistorico = 'historico_v1';
const chaveCacheConcursos = 'cache_concursos_v1';

/// Resumo do que está guardado, para mostrar antes de apagar.
class DadosLocais {
  final int jogos;
  final int concursos;
  const DadosLocais(this.jogos, this.concursos);
  bool get vazio => jogos == 0 && concursos == 0;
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

Future<DadosLocais> lerDadosLocais() async {
  final prefs = await SharedPreferences.getInstance();
  return DadosLocais(
    _tamanhoLista(prefs.getString(chaveHistorico)),
    _tamanhoLista(prefs.getString(chaveCacheConcursos)),
  );
}

/// Apaga tudo o que o app guardou. Usa clear() para cobrir também chaves
/// de versões futuras: o SharedPreferences é só deste app.
Future<void> apagarDadosLocais() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
}

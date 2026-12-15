import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'dados.dart';

/// Resultado de um concurso.
class Concurso {
  final int numero;
  final String data;
  final List<int> dezenas;

  /// Prêmio por ganhador nas faixas 6, 5 e 4 acertos (0 = ninguém ganhou).
  final Map<int, double> premio;

  const Concurso(this.numero, this.data, this.dezenas, this.premio);

  factory Concurso.fromCaixa(Map<String, dynamic> j) {
    final premio = <int, double>{};
    for (final f in (j['listaRateioPremio'] as List? ?? const [])) {
      final faixa = f['faixa'] as int; // 1 = sena, 2 = quina, 3 = quadra
      premio[7 - faixa] = (f['valorPremio'] as num).toDouble();
    }
    final dezenas =
        (j['listaDezenas'] as List).map((e) => int.parse(e.toString())).toList()
          ..sort();
    // Validação: não confiar cegamente em dados vindos da rede.
    if (dezenas.length != 6 || dezenas.any((n) => n < 1 || n > 60)) {
      throw const FormatException('Concurso com dezenas inválidas');
    }
    return Concurso(
      j['numero'] as int,
      j['dataApuracao'] as String? ?? '',
      dezenas,
      premio,
    );
  }

  Map<String, dynamic> toJson() => {
    'n': numero,
    'd': data,
    'z': dezenas,
    'p': premio.map((k, v) => MapEntry('$k', v)),
  };

  factory Concurso.fromJson(Map<String, dynamic> j) => Concurso(
    j['n'] as int,
    j['d'] as String,
    (j['z'] as List).cast<int>(),
    (j['p'] as Map).map(
      (k, v) => MapEntry(int.parse(k as String), (v as num).toDouble()),
    ),
  );
}

/// Cliente da API pública de resultados da Caixa, com cache local incremental.
/// Obs.: não funciona no Flutter Web (a API não manda cabeçalhos CORS).
class CaixaApi {
  static const _base =
      'https://servicebus2.caixa.gov.br/portaldeloterias/api/megasena';
  static const _cacheKey = chaveCacheConcursos;
  final http.Client _http;
  CaixaApi([http.Client? c]) : _http = c ?? http.Client();

  Future<Map<String, dynamic>> _get(String url) async {
    Object? erro;
    for (var tentativa = 0; tentativa < 3; tentativa++) {
      try {
        final r = await _http
            .get(Uri.parse(url), headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        }
        erro = 'HTTP ${r.statusCode}';
      } catch (e) {
        erro = e;
      }
      await Future.delayed(Duration(milliseconds: 600 * (tentativa + 1)));
    }
    throw Exception('Falha ao consultar a Caixa: $erro');
  }

  Future<Concurso> ultimo() async => Concurso.fromCaixa(await _get('$_base/'));

  Future<Map<int, Concurso>> _lerCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return {};
    final cache = <int, Concurso>{};
    try {
      for (final j in jsonDecode(raw) as List) {
        try {
          final c = Concurso.fromJson(j as Map<String, dynamic>);
          final d = c.dezenas.toSet();
          if (d.length == 6 && d.every((n) => n >= 1 && n <= 60)) {
            cache[c.numero] = c;
          }
        } catch (_) {
          // concurso estragado: baixa de novo
        }
      }
    } catch (_) {
      // arquivo corrompido: começa do zero
    }
    return cache;
  }

  Future<void> _salvarCache(Map<int, Concurso> c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(c.values.map((e) => e.toJson()).toList()),
    );
  }

  /// Devolve os últimos [quantidade] concursos (null = todos), baixando só o
  /// que falta no cache, em lotes paralelos.
  Future<List<Concurso>> ultimos(
    int? quantidade, {
    void Function(int feitos, int total)? progresso,
  }) async {
    final atual = await ultimo();
    final cache = await _lerCache();
    cache[atual.numero] = atual;
    final inicio = quantidade == null
        ? 1
        : (atual.numero - quantidade + 1).clamp(1, atual.numero);
    final faltando = [
      for (var n = inicio; n <= atual.numero; n++)
        if (!cache.containsKey(n)) n,
    ];
    const lote = 8;
    for (var i = 0; i < faltando.length; i += lote) {
      final parte = faltando.skip(i).take(lote);
      final res = await Future.wait(
        parte.map((n) async => Concurso.fromCaixa(await _get('$_base/$n'))),
      );
      for (final c in res) {
        cache[c.numero] = c;
      }
      progresso?.call(i + parte.length, faltando.length);
      if ((i ~/ lote) % 10 == 9) await _salvarCache(cache); // salva aos poucos
    }
    await _salvarCache(cache);
    return [
      for (var n = inicio; n <= atual.numero; n++)
        if (cache[n] != null) cache[n]!,
    ];
  }
}

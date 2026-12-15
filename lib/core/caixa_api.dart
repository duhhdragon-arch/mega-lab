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

/// Falha com texto pronto para a tela.
class FalhaCaixa implements Exception {
  final String mensagem;
  const FalhaCaixa(this.mensagem);
  @override
  String toString() => mensagem;
}

/// Cliente da API pública de resultados da Caixa, com cache local incremental.
///
/// O servidor limita a quantidade de pedidos: em rajada, responde 429
/// ("requisições demais") depois de uns 180. Medido em 15/12/2026: 2 por
/// segundo passam sem bloqueio. Por isso só o começo é rápido.
/// Obs.: não funciona no Flutter Web (a API não manda cabeçalhos CORS).
class CaixaApi {
  static const _base =
      'https://servicebus2.caixa.gov.br/portaldeloterias/api/megasena';
  static const _cacheKey = chaveCacheConcursos;
  static const _lote = 4;
  static const _rajada = 80; // concursos baixados sem pausa no começo
  static const _ritmo = Duration(seconds: 2); // por lote, depois da rajada

  final http.Client _http;
  final Future<void> Function(Duration) _esperar; // trocado nos testes
  CaixaApi([http.Client? c, Future<void> Function(Duration)? esperar])
    : _http = c ?? http.Client(),
      _esperar = esperar ?? Future<void>.delayed;

  Future<Map<String, dynamic>> _get(
    String url, {
    void Function(int segundos)? aoLimitar,
  }) async {
    var falhas = 0, limites = 0;
    while (true) {
      int? status;
      try {
        final r = await _http
            .get(Uri.parse(url), headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 15));
        status = r.statusCode;
        if (status == 200) {
          return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        }
      } catch (_) {
        // sem internet, demorou demais ou resposta estranha
      }
      if (status == 429) {
        // Insistir na hora só prolonga o bloqueio: espera cada vez mais.
        if (++limites > 5) {
          throw const FalhaCaixa(
            'O site da Caixa está limitando os downloads agora. O que já '
            'baixou está guardado: tente de novo daqui a alguns minutos.',
          );
        }
        aoLimitar?.call(15 * limites);
        await _esperar(Duration(seconds: 15 * limites));
      } else {
        if (++falhas >= 3) {
          throw FalhaCaixa(
            status == null
                ? 'Não consegui falar com o site da Caixa. Confira a internet '
                      'e tente de novo: o que já baixou está guardado.'
                : 'O site da Caixa respondeu com erro ($status). Tente de '
                      'novo mais tarde: o que já baixou está guardado.',
          );
        }
        await _esperar(Duration(milliseconds: 600 * falhas));
      }
    }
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
  /// que falta no cache. O que baixou fica salvo mesmo se falhar no meio.
  /// [continuar] devolve false quando a tela fechou: o download para.
  Future<List<Concurso>> ultimos(
    int? quantidade, {
    void Function(String texto)? progresso,
    bool Function()? continuar,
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
    final total = faltando.length;
    try {
      for (var i = 0; i < total; i += _lote) {
        if (continuar?.call() == false) {
          throw const FalhaCaixa('Download interrompido.');
        }
        final relogio = Stopwatch()..start();
        await Future.wait([
          for (final n in faltando.skip(i).take(_lote))
            _get(
              '$_base/$n',
              aoLimitar: (s) => progresso?.call(
                'A Caixa pediu uma pausa. Continuo em $s segundos '
                '($i de $total)…',
              ),
            ).then((j) {
              final c = Concurso.fromCaixa(j);
              cache[c.numero] = c; // guarda já: outro do lote pode falhar
            }),
        ]);
        final feitos = (i + _lote).clamp(0, total);
        progresso?.call('Baixando $feitos de $total${_falta(total - feitos)}');
        if ((i ~/ _lote) % 10 == 9) await _salvarCache(cache);
        if (feitos >= _rajada && feitos < total) {
          final resto = _ritmo - relogio.elapsed;
          if (resto > Duration.zero) await _esperar(resto);
        }
      }
    } finally {
      await _salvarCache(cache);
    }
    return [
      for (var n = inicio; n <= atual.numero; n++)
        if (cache[n] != null) cache[n]!,
    ];
  }

  static String _falta(int concursos) {
    final s = concursos ~/ _lote * _ritmo.inSeconds;
    if (s < 60) return '…';
    final m = (s / 60).ceil();
    return ' · uns $m minutos. Só na primeira vez.';
  }
}

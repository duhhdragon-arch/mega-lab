/// Regras das loterias que o app confere e cliente da API de resultados.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'odds.dart' show comb;

class Loteria {
  final String id; // caminho na API da Caixa
  final String nome;
  final int maior; // dezenas vão de 1 a [maior]
  final int sorteadas; // quantas a Caixa sorteia (= dezenas da aposta simples)
  final int minMarcadas;
  final int maxMarcadas;

  /// Faixas premiadas (acertos) e o nome popular de cada uma.
  final Map<int, String> faixas;

  const Loteria({
    required this.id,
    required this.nome,
    required this.maior,
    required this.sorteadas,
    required this.minMarcadas,
    required this.maxMarcadas,
    required this.faixas,
  });

  int get menorFaixa => faixas.keys.reduce((a, b) => a < b ? a : b);

  /// Palavras que identificam a loteria num comprovante lido pela câmera.
  List<String> get palavras => switch (id) {
    'megasena' => const ['MEGA'],
    'quina' => const ['QUINA'],
    _ => const ['LOTOFACIL', 'LOTOFÁCIL', 'LOTO FACIL'],
  };
}

const megaSena = Loteria(
  id: 'megasena',
  nome: 'Mega-Sena',
  maior: 60,
  sorteadas: 6,
  minMarcadas: 6,
  maxMarcadas: 20,
  faixas: {6: 'SENA', 5: 'QUINA', 4: 'QUADRA'},
);

const quina = Loteria(
  id: 'quina',
  nome: 'Quina',
  maior: 80,
  sorteadas: 5,
  minMarcadas: 5,
  maxMarcadas: 15,
  faixas: {5: 'QUINA', 4: 'QUADRA', 3: 'TERNO', 2: 'DUQUE'},
);

const lotofacil = Loteria(
  id: 'lotofacil',
  nome: 'Lotofácil',
  maior: 25,
  sorteadas: 15,
  minMarcadas: 15,
  maxMarcadas: 20,
  faixas: {
    15: '15 PONTOS',
    14: '14 PONTOS',
    13: '13 PONTOS',
    12: '12 PONTOS',
    11: '11 PONTOS',
  },
);

const loterias = [megaSena, quina, lotofacil];

Loteria loteriaPorId(String id) =>
    loterias.firstWhere((l) => l.id == id, orElse: () => megaSena);

/// Valida um jogo: dezenas diferentes, dentro da faixa, quantidade permitida.
/// Devolve o jogo ordenado ou null.
List<int>? validarJogo(Loteria l, Iterable<int> dezenas) {
  final d = dezenas.toSet().toList()..sort();
  if (d.length < l.minMarcadas || d.length > l.maxMarcadas) return null;
  if (d.any((n) => n < 1 || n > l.maior)) return null;
  return d;
}

class Resultado {
  final Loteria loteria;
  final int numero;
  final String data;
  final List<int> dezenas;
  final bool acumulou;

  /// Prêmio por ganhador em cada faixa (acertos → R$). 0 = ninguém ganhou.
  final Map<int, double> premio;

  const Resultado(
    this.loteria,
    this.numero,
    this.data,
    this.dezenas,
    this.premio,
    this.acumulou,
  );

  /// Lê o JSON da Caixa. Dados da rede não são confiáveis: valida tudo.
  factory Resultado.fromCaixa(Loteria l, Map<String, dynamic> j) {
    final dezenas =
        (j['listaDezenas'] as List).map((e) => int.parse(e.toString())).toList()
          ..sort();
    if (dezenas.length != l.sorteadas ||
        dezenas.toSet().length != l.sorteadas ||
        dezenas.any((n) => n < 1 || n > l.maior)) {
      throw const FormatException('Resultado com dezenas inválidas');
    }
    final premio = <int, double>{};
    for (final f in (j['listaRateioPremio'] as List? ?? const [])) {
      // "descricaoFaixa": "5 acertos" é mais seguro que o número da faixa,
      // que muda de sentido entre as loterias.
      final m = RegExp(r'(\d+)').firstMatch('${f['descricaoFaixa']}');
      final acertos = m == null ? null : int.parse(m.group(1)!);
      if (acertos != null && l.faixas.containsKey(acertos)) {
        premio[acertos] = (f['valorPremio'] as num? ?? 0).toDouble();
      }
    }
    return Resultado(
      l,
      j['numero'] as int,
      j['dataApuracao'] as String? ?? '',
      dezenas,
      premio,
      j['acumulado'] == true,
    );
  }
}

/// Prêmios de cada faixa que uma aposta de [k] dezenas recebe com [acertos].
/// Aposta com mais dezenas = todas as apostas simples contidas nela:
/// C(acertos, f) · C(k − acertos, sorteadas − f) prêmios na faixa f.
Map<int, int> premiosDoJogo(Loteria l, int k, int acertos) => {
  for (final f in l.faixas.keys)
    if (comb(acertos, f) * comb(k - acertos, l.sorteadas - f) > 0)
      f: comb(acertos, f) * comb(k - acertos, l.sorteadas - f),
};

class Conferencia {
  final List<int> jogo;
  final Set<int> acertadas;
  final Map<int, int> premios; // faixa → quantidade
  final double valor; // soma estimada pelo rateio publicado
  const Conferencia(this.jogo, this.acertadas, this.premios, this.valor);
  bool get ganhou => premios.isNotEmpty;
  int get acertos => acertadas.length;
}

Conferencia conferir(Resultado r, List<int> jogo) {
  final acertadas = jogo.where(r.dezenas.contains).toSet();
  final premios = premiosDoJogo(r.loteria, jogo.length, acertadas.length);
  var valor = 0.0;
  premios.forEach((f, q) => valor += q * (r.premio[f] ?? 0));
  return Conferencia(jogo, acertadas, premios, valor);
}

/// Frase curta e clara do resultado de um jogo (também usada na leitura em voz).
String frase(Loteria l, Conferencia c) {
  if (!c.ganhou) {
    return c.acertos == 1
        ? 'Acertou 1 número. Não foi premiado.'
        : 'Acertou ${c.acertos} números. Não foi premiado.';
  }
  final faixas = (c.premios.keys.toList()..sort((a, b) => b - a))
      .map(
        (f) => c.premios[f] == 1
            ? l.faixas[f]!
            : '${c.premios[f]} prêmios de ${l.faixas[f]}',
      )
      .join(' e ');
  return 'Acertou ${c.acertos} números. GANHOU: $faixas!';
}

class LoteriasApi {
  static const _base = 'https://servicebus2.caixa.gov.br/portaldeloterias/api';
  final http.Client _http;
  final _cache = <String, Resultado>{};
  final _ultimo = <String, int>{}; // último concurso conhecido de cada loteria
  LoteriasApi([http.Client? c]) : _http = c ?? http.Client();

  /// Resultado de um concurso (null = o último). Lança exceção com uma
  /// mensagem simples para mostrar na tela.
  Future<Resultado> resultado(Loteria l, [int? concurso]) async {
    if (concurso != null) {
      final c = _cache['${l.id}/$concurso'];
      if (c != null) return c;
      // A Caixa responde "erro 500" para concurso que não existe: não dá para
      // diferenciar de um erro de verdade. Então compara com o último.
      final ultimo = _ultimo[l.id] ?? (await resultado(l)).numero;
      if (concurso > ultimo) {
        throw Exception(
          'O concurso $concurso ainda não foi sorteado. O último é o $ultimo.',
        );
      }
      if (concurso < 1) throw Exception('Esse concurso não existe.');
      if (concurso == ultimo && _cache['${l.id}/'] != null) {
        return _cache['${l.id}/']!;
      }
    }
    final url = '$_base/${l.id}/${concurso ?? ''}';
    for (var t = 0; t < 3; t++) {
      try {
        final r = await _http
            .get(Uri.parse(url), headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          final res = Resultado.fromCaixa(
            l,
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>,
          );
          _cache['${l.id}/${concurso ?? ''}'] = res;
          if (concurso == null) _ultimo[l.id] = res.numero;
          return res;
        }
      } catch (_) {
        // sem internet, demorou demais ou resposta estranha: tenta de novo
      }
      if (t < 2) await Future.delayed(Duration(milliseconds: 600 * (t + 1)));
    }
    throw Exception(
      'Não consegui falar com o site da Caixa. '
      'Confira a internet e tente de novo.',
    );
  }
}

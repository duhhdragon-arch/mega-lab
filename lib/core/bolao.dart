/// Bolão com comprovante (commit-reveal).
///
/// 1. Compromisso: antes do sorteio, o organizador publica só o SHA-256 da
///    lista (jogos + participantes + segredo aleatório).
/// 2. Revelação: depois, publica a lista. Qualquer um refaz o SHA-256: se
///    bater, a lista é a mesma de antes do sorteio.
///
/// O segredo (nonce de 256 bits) impede descobrir a lista por tentativa: sem
/// ele, daria para testar jogos e nomes prováveis até achar o mesmo hash.
///
/// O que isto NÃO prova: que a aposta foi paga na lotérica.
library;

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dados.dart';
import 'generator.dart';
import 'loterias.dart';

const maxJogosBolao = 50;
const maxParticipantes = 100;
const maxCotasPorPessoa = 100;
const maxNome = 40;

final _hex64 = RegExp(r'^[0-9a-f]{64}$');

/// Tira do nome o que poderia enganar quem lê ou quebrar a mensagem: quebras
/// de linha, caracteres invisíveis, os que invertem a direção do texto (bidi)
/// e os de formatação do WhatsApp. Devolve null se não sobrar nada.
String? limparNome(String s) {
  final n = s
      .replaceAll(
        RegExp(
          r'[\u0000-\u001F\u007F-\u009F\u061C\u200B\u200E\u200F'
          r'\u2028-\u202E\u2060-\u2069\uFEFF]',
        ),
        ' ',
      )
      .replaceAll(RegExp(r'[*_~`]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return n.isEmpty || n.length > maxNome ? null : n;
}

class Participante {
  final String nome;
  final int cotas;
  const Participante(this.nome, this.cotas);
}

/// Um bolão fechado. Não muda depois de criado: mudar qualquer coisa
/// mudaria o código.
class Bolao {
  final Loteria loteria;
  final int concurso;
  final List<List<int>> jogos;
  final List<Participante> participantes;
  final String segredo; // 64 dígitos hexadecimais

  Bolao._(
    this.loteria,
    this.concurso,
    this.jogos,
    this.participantes,
    this.segredo,
  );

  /// Único jeito de montar um bolão: valida tudo, venha da tela, do disco ou
  /// de uma mensagem colada. Lança [FormatException] com texto para a tela.
  factory Bolao({
    required Loteria loteria,
    required int concurso,
    required List<List<int>> jogos,
    required List<Participante> participantes,
    String? segredo,
  }) {
    if (concurso < 1 || concurso > 999999) {
      throw const FormatException('Número do concurso inválido.');
    }
    if (jogos.isEmpty || jogos.length > maxJogosBolao) {
      throw const FormatException('O bolão precisa de 1 a 50 jogos.');
    }
    final js = <List<int>>[];
    for (final j in jogos) {
      final v = validarJogo(loteria, j);
      if (v == null || v.length != j.length) {
        throw const FormatException('Há um jogo com dezenas inválidas.');
      }
      js.add(List.unmodifiable(v));
    }
    if (participantes.isEmpty || participantes.length > maxParticipantes) {
      throw const FormatException('O bolão precisa de 1 a 100 participantes.');
    }
    final vistos = <String>{};
    for (final p in participantes) {
      if (limparNome(p.nome) != p.nome) {
        throw const FormatException('Há um nome de participante inválido.');
      }
      if (!vistos.add(p.nome.toLowerCase())) {
        throw FormatException('O nome "${p.nome}" está repetido.');
      }
      if (p.cotas < 1 || p.cotas > maxCotasPorPessoa) {
        throw const FormatException('Cada pessoa pode ter de 1 a 100 cotas.');
      }
    }
    final s = segredo ?? novoSegredo();
    if (!_hex64.hasMatch(s)) throw const FormatException('Segredo inválido.');
    return Bolao._(
      loteria,
      concurso,
      List.unmodifiable(js),
      List.unmodifiable(participantes),
      s,
    );
  }

  /// O compromisso. O conteúdo vai em JSON (e não num texto corrido) para não
  /// haver duas listas diferentes que virem a mesma sequência de bytes.
  late final String codigo = sha256
      .convert(
        utf8.encode(
          jsonEncode([
            'mega-lab-bolao-v1',
            loteria.id,
            concurso,
            jogos,
            [
              for (final p in participantes) [p.nome, p.cotas],
            ],
            segredo,
          ]),
        ),
      )
      .toString();

  int get totalCotas => participantes.fold(0, (s, p) => s + p.cotas);

  // Dinheiro em centavos inteiros: com double, as partes podem não fechar.
  int get custoCentavos =>
      jogos.fold(0, (s, j) => s + (loteria.preco(j.length) * 100).round());

  /// Arredondado para cima, para a soma das cotas cobrir a aposta.
  int get cotaCentavos => (custoCentavos + totalCotas - 1) ~/ totalCotas;

  Map<String, dynamic> toJson() => {
    'l': loteria.id,
    'c': concurso,
    'j': jogos,
    'p': [
      for (final p in participantes) [p.nome, p.cotas],
    ],
    's': segredo,
  };

  factory Bolao.fromJson(Map<String, dynamic> j) => Bolao(
    loteria: loterias.firstWhere((l) => l.id == j['l']),
    concurso: j['c'] as int,
    jogos: [for (final x in j['j'] as List) (x as List).cast<int>()],
    participantes: [
      for (final p in j['p'] as List)
        Participante((p as List)[0] as String, p[1] as int),
    ],
    segredo: j['s'] as String,
  );

  /// Mensagem para o grupo ANTES do sorteio. Não mostra jogos nem nomes.
  String get mensagemCodigo =>
      'Bolão ${loteria.nome}, concurso $concurso\n'
      '${jogos.length} jogo(s), $totalCotas cota(s)\n'
      'Código: $codigo\n'
      'Guarde esta mensagem. Quando eu mandar a lista, confira no Mega Lab '
      'se ela é a mesma de agora.';

  /// Mensagem com a lista. De propósito, não repete o código: quem confere
  /// tem que buscar o código na mensagem antiga, senão não prova nada.
  String get mensagemLista => [
    'Lista do bolão (Mega Lab)',
    'Loteria: ${loteria.nome}',
    'Concurso: $concurso',
    for (final j in jogos)
      'Jogo: ${j.map((n) => n.toString().padLeft(2, '0')).join(' ')}',
    for (final p in participantes) 'Cota: ${p.cotas} x ${p.nome}',
    'Segredo: $segredo',
  ].join('\n');
}

/// 256 bits do gerador criptográfico do sistema, em hexadecimal.
String novoSegredo([Random? rng]) {
  final r = rng ?? Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      r.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// Lê a mensagem com a lista. Linhas desconhecidas são ignoradas: o que vale
/// é o que o app mostra na tela, não o texto em volta.
Bolao lerLista(String texto) {
  if (texto.length > 50000) throw const FormatException('Texto longo demais.');
  String? loteria, concurso, segredo;
  final jogos = <List<int>>[];
  final pessoas = <Participante>[];
  String unico(String? antes, String novo, String campo) => antes == null
      ? novo
      : throw FormatException('A lista tem mais de um campo "$campo".');
  for (final linha in const LineSplitter().convert(texto)) {
    final m = RegExp(
      r'^\s*(Loteria|Concurso|Jogo|Cota|Segredo):\s*(.+?)\s*$',
      caseSensitive: false,
    ).firstMatch(linha);
    if (m == null) continue;
    final v = m[2]!;
    switch (m[1]!.toLowerCase()) {
      case 'loteria':
        loteria = unico(loteria, v, 'Loteria');
      case 'concurso':
        concurso = unico(concurso, v, 'Concurso');
      case 'segredo':
        segredo = unico(segredo, v.toLowerCase(), 'Segredo');
      case 'jogo':
        if (!RegExp(r'^\d{1,2}( \d{1,2})*$').hasMatch(v)) {
          throw const FormatException('Há um jogo que não consegui ler.');
        }
        jogos.add(v.split(' ').map(int.parse).toList());
      case 'cota':
        final c = RegExp(r'^(\d{1,3}) x (.+)$').firstMatch(v);
        if (c == null) {
          throw const FormatException('Há uma cota que não consegui ler.');
        }
        pessoas.add(Participante(c[2]!, int.parse(c[1]!)));
    }
  }
  final l = loterias
      .where((x) => x.nome.toLowerCase() == loteria?.toLowerCase())
      .firstOrNull;
  final n = int.tryParse(concurso ?? '');
  if (l == null || n == null || segredo == null) {
    throw const FormatException(
      'Não achei a lista nesse texto. Cole a mensagem inteira, da linha '
      '"Loteria" até a linha "Segredo".',
    );
  }
  return Bolao(
    loteria: l,
    concurso: n,
    jogos: jogos,
    participantes: pessoas,
    segredo: segredo,
  );
}

/// Acha o código na mensagem enviada antes do sorteio (ou só o código).
String lerCodigo(String texto) {
  if (RegExp(r'Segredo:', caseSensitive: false).hasMatch(texto)) {
    throw const FormatException(
      'Essa é a mensagem com a lista. No campo do código vai a mensagem '
      'que chegou ANTES do sorteio.',
    );
  }
  final achados = RegExp(r'(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])')
      .allMatches(texto.toLowerCase())
      .map((m) => m[0]!)
      .toSet();
  if (achados.isEmpty) {
    throw const FormatException(
      'Não achei o código. Ele tem 64 letras e números.',
    );
  }
  if (achados.length > 1) {
    throw const FormatException(
      'Há mais de um código nesse texto. Cole só a mensagem do seu bolão.',
    );
  }
  return achados.single;
}

/// Maior quantidade de dezenas que [jogo] repete de algum dos [outros].
int maiorRepeticao(List<int> jogo, List<List<int>> outros) {
  final s = jogo.toSet();
  return outros.fold(0, (m, o) => max(m, o.where(s.contains).length));
}

/// Gera [quantidade] jogos espalhados: tenta que dois jogos nunca tenham em
/// comum dezenas suficientes para uma faixa de prêmio (na Mega, no máximo 3).
/// Se não couber (Lotofácil com muitas dezenas), fica com o candidato que
/// menos repete. A chance do prêmio principal é a mesma: só evita que os
/// jogos ganhem e percam todos juntos.
List<List<int>> gerarJogosBolao(
  Loteria l,
  int quantidade,
  int k, {
  bool filtrar = true,
  List<int> fixos = const [],
  Random? rng,
}) {
  final r = rng ?? Random.secure();
  final limite = l.menorFaixa - 1;
  final teto = filtrar
      ? tetoDeMultidao(k, loteria: l, fixos: fixos, rng: r)
      : null;
  final jogos = <List<int>>[];
  while (jogos.length < quantidade) {
    List<int>? melhor;
    var menos = 1 << 30;
    for (var t = 0; t < 300 && menos > limite; t++) {
      final j = gerarJogo(
        k,
        loteria: l,
        filtrar: filtrar,
        fixos: fixos,
        teto: teto,
        rng: r,
      ).dezenas;
      final rep = maiorRepeticao(j, jogos);
      if (rep < menos) {
        menos = rep;
        melhor = j;
      }
    }
    jogos.add(melhor!);
  }
  return jogos;
}

/// Prêmio do bolão dividido pelas cotas, em centavos.
class Rateio {
  final int total;
  final List<int> partes; // na ordem dos participantes
  const Rateio(this.total, this.partes);

  /// Centavos que não dão para dividir por igual.
  int get sobra => total - partes.fold(0, (s, p) => s + p);
}

Rateio ratear(Bolao b, Resultado r) {
  if (r.loteria != b.loteria || r.numero != b.concurso) {
    throw ArgumentError('Resultado de outro concurso');
  }
  final total = b.jogos.fold(
    0,
    (s, j) => s + (conferir(r, j).valor * 100).round(),
  );
  return Rateio(total, [
    for (final p in b.participantes) total * p.cotas ~/ b.totalCotas,
  ]);
}

/// Bolões guardados no aparelho.
class Boloes {
  final List<Bolao> lista;
  Boloes._(this.lista);

  static Future<Boloes> carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final lista = <Bolao>[];
    try {
      final raw = prefs.getString(chaveBoloes);
      for (final j in raw == null ? const [] : jsonDecode(raw) as List) {
        try {
          lista.add(Bolao.fromJson(j as Map<String, dynamic>));
        } catch (_) {
          // um bolão estragado não derruba os outros
        }
      }
    } catch (_) {
      // dado corrompido: começa vazio
    }
    return Boloes._(lista);
  }

  Future<void> _salvar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveBoloes, jsonEncode(lista));
  }

  Future<void> adicionar(Bolao b) async {
    lista.insert(0, b);
    await _salvar();
  }

  Future<void> remover(Bolao b) async {
    lista.removeWhere((x) => x.codigo == b.codigo);
    await _salvar();
  }
}

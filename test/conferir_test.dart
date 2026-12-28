import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mega_lab/core/dados.dart';
import 'package:mega_lab/core/leitor_bilhete.dart';
import 'package:mega_lab/core/loterias.dart';
import 'package:mega_lab/core/meus_jogos.dart';
import 'package:mega_lab/ui/conferir_tab.dart';
import 'package:mega_lab/ui/formato.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Respostas reais da API da Caixa (29/11/2026), resumidas.
Map<String, dynamic> _json(Loteria l, int n) => switch (l.id) {
  'megasena' => {
    'numero': n,
    'dataApuracao': '29/11/2026',
    'acumulado': true,
    'listaDezenas': ['03', '29', '30', '39', '44', '51'],
    'listaRateioPremio': [
      {'descricaoFaixa': '6 acertos', 'faixa': 1, 'valorPremio': 0},
      {'descricaoFaixa': '5 acertos', 'faixa': 2, 'valorPremio': 40340.53},
      {'descricaoFaixa': '4 acertos', 'faixa': 3, 'valorPremio': 818.19},
    ],
    // Campos do próximo concurso (valores reais de 05/12/2026).
    'numeroConcursoProximo': n + 1,
    'dataProximoConcurso': '06/12/2026',
    'valorEstimadoProximoConcurso': 130000000.0,
    'valorAcumuladoProximoConcurso': 117708999.9,
    'valorAcumuladoConcursoEspecial': 173139886.81,
  },
  'quina' => {
    'numero': n,
    'dataApuracao': '29/11/2026',
    'acumulado': false,
    'listaDezenas': ['01', '20', '48', '54', '63'],
    'listaRateioPremio': [
      {'descricaoFaixa': '5 acertos', 'faixa': 1, 'valorPremio': 39642033.3},
      {'descricaoFaixa': '4 acertos', 'faixa': 2, 'valorPremio': 9193.2},
      {'descricaoFaixa': '3 acertos', 'faixa': 3, 'valorPremio': 115.28},
      {'descricaoFaixa': '2 acertos', 'faixa': 4, 'valorPremio': 4.34},
    ],
  },
  _ => {
    'numero': n,
    'dataApuracao': '29/11/2026',
    'acumulado': false,
    'listaDezenas': [
      for (final d in [3, 4, 5, 8, 10, 12, 13, 14, 16, 17, 18, 21, 22, 23, 25])
        '$d',
    ],
    'listaRateioPremio': [
      for (final (a, v) in [
        (15, 1435245.13),
        (14, 1999.59),
        (13, 35),
        (12, 14),
        (11, 7),
      ])
        {'descricaoFaixa': '$a acertos', 'faixa': 16 - a, 'valorPremio': v},
    ],
  },
};

http.Client _clienteFalso() => MockClient((req) async {
  final partes = req.url.pathSegments.where((s) => s.isNotEmpty).toList();
  final l = loteriaPorId(partes[2]);
  final n = partes.length > 3 ? int.parse(partes[3]) : 3092;
  if (n > 3092) return http.Response('{"exceptionMessage":"x"}', 500);
  return http.Response(
    jsonEncode(_json(l, n)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
});

void main() {
  group('Prêmios', () {
    test('Mega: 7 dezenas e 6 acertos = 1 sena + 6 quinas', () {
      expect(premiosDoJogo(megaSena, 7, 6), {6: 1, 5: 6});
    });
    test('Mega: 6 dezenas e 3 acertos = nada', () {
      expect(premiosDoJogo(megaSena, 6, 3), isEmpty);
    });
    test('Quina: 2 acertos = duque', () {
      expect(premiosDoJogo(quina, 5, 2), {2: 1});
    });
    test('Lotofácil: 16 dezenas e 15 acertos = 1×15 + 15×14', () {
      expect(premiosDoJogo(lotofacil, 16, 15), {15: 1, 14: 15});
    });
    test('valor somado pelo rateio publicado', () {
      final r = Resultado.fromCaixa(megaSena, _json(megaSena, 3092));
      final c = conferir(r, [3, 29, 30, 39, 1, 2]); // quadra
      expect(c.acertos, 4);
      expect(c.premios, {4: 1});
      expect(c.valor, closeTo(818.19, 1e-9));
      expect(frase(megaSena, c), contains('QUADRA'));
    });
    test('frase sem prêmio', () {
      final r = Resultado.fromCaixa(quina, _json(quina, 7173));
      expect(
        frase(quina, conferir(r, [1, 2, 3, 4, 5])),
        'Acertou 1 número. Não foi premiado.',
      );
    });
  });

  group('Resultado da Caixa', () {
    test('lê as 3 loterias', () {
      for (final l in loterias) {
        final r = Resultado.fromCaixa(l, _json(l, 10));
        expect(r.dezenas.length, l.sorteadas);
        expect(r.premio.keys.toSet(), l.faixas.keys.toSet());
      }
    });
    test('recusa dezena fora da faixa', () {
      final j = _json(megaSena, 1)
        ..['listaDezenas'] = ['01', '02', '03', '04', '05', '61'];
      expect(() => Resultado.fromCaixa(megaSena, j), throwsFormatException);
    });
    test('recusa dezena repetida', () {
      final j = _json(megaSena, 1)
        ..['listaDezenas'] = ['01', '01', '03', '04', '05', '06'];
      expect(() => Resultado.fromCaixa(megaSena, j), throwsFormatException);
    });
    test('lê o próximo concurso (data, estimado, acumulado, especial)', () {
      final p = Resultado.fromCaixa(megaSena, _json(megaSena, 3094)).proximo!;
      expect(p.numero, 3095);
      expect(p.data, DateTime(2026, 12, 6));
      expect(p.estimado, 130000000.0);
      expect(p.acumulado, 117708999.9);
      expect(p.especial, 173139886.81);
      expect(dataComDia(p.data), 'domingo, 06/12/2026');
      expect(reaisGrande(p.estimado), 'R\$ 130 milhões');
      expect(reaisGrande(p.acumulado), 'R\$ 117,7 milhões');
      expect(reaisGrande(1e6), 'R\$ 1 milhão');
      expect(reaisGrande(2.5e9), 'R\$ 2,5 bilhões');
      expect(reaisGrande(818.19), 'R\$ 818,19');
    });
    test('próximo sorteio na leitura em voz', () {
      final p = Resultado.fromCaixa(megaSena, _json(megaSena, 3094)).proximo!;
      expect(
        fraseProximo(megaSena, p),
        'Próximo sorteio: domingo, 6 de dezembro. '
        'Prêmio estimado: 130 milhões de reais. '
        'Acumulado: 117,7 milhões de reais.',
      );
      expect(reaisFalado(1e6), '1 milhão de reais');
    });
    test('chance em escala humana (tabela oficial da Caixa)', () {
      expect(megaSena.combinacoes, 50063860);
      expect(quina.combinacoes, 24040016);
      expect(lotofacil.combinacoes, 3268760);
      expect(
        fraseChance(megaSena),
        'Chance com uma aposta simples: 1 em 50.063.860. '
        'É como adivinhar um dia sorteado entre os próximos 137.161 anos.',
      );
      expect(fraseChance(lotofacil), contains('8.956 anos'));
    });
    test('próximo concurso estranho é ignorado sem quebrar o resultado', () {
      for (final (campo, valor) in [
        ('dataProximoConcurso', '31/02/2026'),
        ('dataProximoConcurso', '<script>'),
        ('numeroConcursoProximo', 9999),
        ('valorEstimadoProximoConcurso', -1),
        ('valorEstimadoProximoConcurso', '130 milhões'),
        ('valorEstimadoProximoConcurso', 1e15),
      ]) {
        final j = _json(megaSena, 3094)..[campo] = valor;
        final r = Resultado.fromCaixa(megaSena, j);
        expect(r.proximo, isNull, reason: '$campo = $valor');
        expect(r.dezenas.length, 6);
      }
      // Quina e Lotofácil do exemplo não trazem os campos: sem quadro.
      expect(Resultado.fromCaixa(quina, _json(quina, 1)).proximo, isNull);
    });
    test('concurso que não existe dá mensagem clara', () async {
      final api = LoteriasApi(_clienteFalso());
      expect(
        api.resultado(megaSena, 9999),
        throwsA(
          predicate(
            (e) => '$e'.contains('ainda não foi sorteado. O último é o 3092'),
          ),
        ),
      );
    });
  });

  group('Leitor do bilhete', () {
    test('comprovante da Mega com letras e teimosinha', () {
      const texto = '''
CAIXA
MEGA-SENA
CONCURSOS: 3090 A 3093
A 03 14 25 36 47 58
B 05 1O 22 31 44 60
VALOR R\$ 12,00
29/11/2026 18:30:12
''';
      final b = lerBilhete(texto);
      expect(b.loteria, megaSena);
      expect(b.concurso, 3090);
      expect(b.concursoFinal, 3093);
      expect(b.jogos, [
        [3, 14, 25, 36, 47, 58],
        [5, 10, 22, 31, 44, 60], // "1O" lido como 10
      ]);
    });
    test('comprovante digital da Caixa ("Aposta A: 6-24-...")', () {
      // Formato do PDF do app/site Loterias CAIXA (dados pessoais omitidos).
      const texto = '''
2° Via - Comprovante da aposta na Mega-Sena
CAIXA
R\$ 12,00
28/11/2026
20:46:11
Aposta realizada com sucesso!
Número do Concurso
Data do Concurso
3092
29/11/2026
Apostas
Aposta A: 6-24-31-36-51-59
Aposta B: 10-11-13-29-31-55
Código da Operação
00000000000
''';
      final b = lerBilhete(texto);
      expect(b.loteria, megaSena);
      expect(b.concurso, 3092);
      expect(b.concursoFinal, isNull);
      expect(b.jogos, [
        [6, 24, 31, 36, 51, 59],
        [10, 11, 13, 29, 31, 55],
      ]);
    });
    test('Lotofácil com o jogo quebrado em 3 linhas', () {
      const texto = '''
LOTOFACIL
CONCURSO 3841
A 01 02 03 04 05
06 07 08 09 10
11 12 13 14 15
''';
      final b = lerBilhete(texto);
      expect(b.loteria, lotofacil);
      expect(b.concurso, 3841);
      expect(b.jogos, [
        [for (var i = 1; i <= 15; i++) i],
      ]);
    });
    test('Quina sem letra, um jogo por linha', () {
      const texto = 'QUINA\nCONCURSO 7173\n01 20 48 54 63\n02 11 33 70 80\n';
      final b = lerBilhete(texto);
      expect(b.loteria, quina);
      expect(b.jogos.length, 2);
    });
    test('número fora da faixa invalida o jogo (pede correção)', () {
      final b = lerBilhete('MEGA-SENA\nA 03 14 25 36 47 99\n');
      expect(b.jogos, isEmpty);
    });
    test('texto sem jogo', () {
      final b = lerBilhete('foto borrada', padrao: quina);
      expect(b.loteria, quina);
      expect(b.jogos, isEmpty);
    });
  });

  group('Meus jogos', () {
    test('guarda, não repete e revalida ao carregar', () async {
      SharedPreferences.setMockInitialValues({});
      final m = await MeusJogos.carregar();
      expect(
        await m.adicionar(megaSena, [
          [1, 2, 3, 4, 5, 6],
        ]),
        1,
      );
      expect(
        await m.adicionar(megaSena, [
          [1, 2, 3, 4, 5, 6],
        ]),
        0,
      );
      final m2 = await MeusJogos.carregar();
      expect(m2.de(megaSena), [
        [1, 2, 3, 4, 5, 6],
      ]);
      expect((await lerDadosLocais()).conferir, 1);
    });
    test('arquivo mexido: jogo inválido é descartado', () async {
      SharedPreferences.setMockInitialValues({
        chaveMeusJogos:
            '{"megasena":[[1,2,3,4,5,6],[1,2,3,4,5,99]],"xyz":[[1]]}',
      });
      final m = await MeusJogos.carregar();
      expect(m.de(megaSena), [
        [1, 2, 3, 4, 5, 6],
      ]);
      expect(m.total, 1);
    });
  });

  group('Tela Conferir', () {
    for (final escala in [1.0, 1.3 * 1.3]) {
      testWidgets('mostra prêmio sem estourar (texto ×$escala)', (t) async {
        SharedPreferences.setMockInitialValues({
          chaveMeusJogos: '{"megasena":[[3,29,30,39,1,2],[7,8,9,10,11,12]]}',
        });
        t.view.physicalSize = const Size(360 * 3, 780 * 3);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(360, 780),
                textScaler: TextScaler.linear(escala),
              ),
              child: Scaffold(
                body: ConferirTab(api: LoteriasApi(_clienteFalso())),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Concurso 3092'), findsOneWidget);
        await t.scrollUntilVisible(find.text('R\$ 130 milhões'), 200);
        expect(find.text('Próximo sorteio · concurso 3093'), findsOneWidget);
        expect(find.text('Acumulado: R\$ 117,7 milhões'), findsOneWidget);
        expect(find.textContaining('Mega da Virada já tem'), findsOneWidget);
        await t.scrollUntilVisible(find.text('Você tem 1 jogo premiado!'), 200);
        await t.scrollUntilVisible(find.textContaining('QUADRA'), 200);
        expect(find.textContaining('R\$ 818,19'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('trocar para Quina busca o resultado dela', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ConferirTab(api: LoteriasApi(_clienteFalso()))),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Quina'));
      await t.pumpAndSettle();
      expect(find.text('20'), findsOneWidget); // dezena sorteada da Quina
      expect(find.textContaining('Marque o seu jogo'), findsOneWidget);
    });
  });
}

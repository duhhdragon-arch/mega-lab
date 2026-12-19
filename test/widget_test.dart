import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_lab/core/caixa_api.dart';
import 'package:mega_lab/core/dados.dart';
import 'package:mega_lab/core/generator.dart';
import 'package:mega_lab/core/historico.dart';
import 'package:mega_lab/core/loterias.dart';
import 'package:mega_lab/core/meus_jogos.dart';
import 'package:mega_lab/core/mt19937.dart';
import 'package:mega_lab/core/odds.dart';
import 'package:mega_lab/core/patterns.dart';
import 'package:mega_lab/core/simulation.dart';
import 'package:mega_lab/main.dart';
import 'package:mega_lab/ui/formato.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Chances (tabela oficial da Caixa)', () {
    test('total de combinações', () => expect(totalCombinacoes, 50063860));
    test('aposta de 6', () {
      expect(umEm(probAcertos(6, 6)), 50063860);
      expect(umEm(probAcertos(6, 5)), 154518);
      expect(umEm(probAcertos(6, 4)), 2332);
    });
    test('aposta de 20', () {
      expect(umEm(probAcertos(20, 6)), 1292);
      expect(umEm(probAcertos(20, 5)), 81);
      expect(umEm(probAcertos(20, 4)), 13);
    });
    test('preços', () {
      expect(preco(6), 6);
      expect(preco(7), 42);
      expect(preco(20), 232560);
    });
    test('chance por real é constante', () {
      final base = probAcertos(6, 6) / preco(6);
      for (var k = 7; k <= 20; k++) {
        expect(probAcertos(k, 6) / preco(k), closeTo(base, base * 1e-9));
      }
    });
    test('7 dezenas com 6 acertos = 1 sena + 6 quinas', () {
      expect(premiosNaFaixa(7, 6, 6), 1);
      expect(premiosNaFaixa(7, 6, 5), 6);
      expect(premiosNaFaixa(7, 6, 4), 0);
    });
  });

  group('Gerador', () {
    test('dezenas distintas, ordenadas, de 1 a 60', () {
      for (var k = 6; k <= 20; k++) {
        final d = sortear(k);
        expect(d.length, k);
        expect(d.toSet().length, k);
        expect(d.every((n) => n >= 1 && n <= 60), isTrue);
        expect(d, [...d]..sort());
      }
    });
    test('sem viés grosseiro: cada dezena ~10% das vezes', () {
      final r = Random(42);
      final cont = List.filled(61, 0);
      const n = 60000;
      for (var i = 0; i < n; i++) {
        for (final d in sortear(6, rng: r)) {
          cont[d]++;
        }
      }
      for (var d = 1; d <= 60; d++) {
        expect(cont[d] / n, closeTo(0.1, 0.01));
      }
    });
    test('filtro devolve jogo limpo', () {
      for (var i = 0; i < 200; i++) {
        expect(gerarJogo(6).analise.limpo, isTrue);
      }
    });
  });

  group('Mais números acima de 31', () {
    test('mínimo é mais da metade', () {
      expect(minimoAltas(5), 3);
      expect(minimoAltas(6), 4);
      expect(minimoAltas(7), 4);
      expect(minimoAltas(15), 8);
      expect(contarAltas([1, 31, 32, 60]), 2);
    });
    test('só onde há dezenas acima de 31', () {
      expect(temDezenasAltas(megaSena), isTrue);
      expect(temDezenasAltas(quina), isTrue);
      expect(temDezenasAltas(lotofacil), isFalse);
    });
    test('jogo tem mais da metade acima de 31, válido e sem repetir', () {
      final r = Random(7);
      for (final l in [megaSena, quina]) {
        for (var k = l.minMarcadas; k <= l.maxGerar; k++) {
          for (var i = 0; i < 50; i++) {
            for (final filtrar in [false, true]) {
              final d = gerarJogo(
                k,
                loteria: l,
                filtrar: filtrar,
                maisAltas: true,
                rng: r,
              ).dezenas;
              expect(d.length, k);
              expect(d.toSet().length, k);
              expect(d.every((n) => n >= 1 && n <= l.maior), isTrue);
              expect(contarAltas(d), greaterThanOrEqualTo(minimoAltas(k)));
            }
          }
        }
      }
    });
    test('sem viés entre as dezenas acima de 31', () {
      // Cada dezena de 32 a 60 deve sair com a mesma frequência
      // (o mesmo vale para as de 1 a 31, entre si).
      final r = Random(3);
      final cont = List.filled(61, 0);
      const n = 30000;
      for (var i = 0; i < n; i++) {
        for (final d in sortearMaisAltas(6, rng: r)) {
          cont[d]++;
        }
      }
      double media(Iterable<int> xs) =>
          xs.map((d) => cont[d]).reduce((a, b) => a + b) / xs.length;
      final altas = [for (var d = 32; d <= 60; d++) d];
      final baixas = [for (var d = 1; d <= 31; d++) d];
      final mA = media(altas), mB = media(baixas);
      for (final d in altas) {
        expect(cont[d], closeTo(mA, mA * 0.08));
      }
      for (final d in baixas) {
        expect(cont[d], closeTo(mB, mB * 0.12));
      }
      expect(mA, greaterThan(mB)); // puxa mesmo para cima de 31
    });
    test('Lotofácil ignora a opção', () {
      final d = gerarJogo(15, loteria: lotofacil, maisAltas: true).dezenas;
      expect(d.every((n) => n <= 25), isTrue);
    });
    test('popularidade cai com mais dezenas acima de 31', () {
      final r = Random(5);
      double mediaPop(bool altas) {
        var s = 0;
        for (var i = 0; i < 2000; i++) {
          s += gerarJogo(6, filtrar: false, maisAltas: altas, rng: r)
              .analise
              .popularidade;
        }
        return s / 2000;
      }

      expect(mediaPop(true), lessThan(mediaPop(false)));
    });
  });

  group('Quina e Lotofácil', () {
    test('sorteio dentro da faixa de cada loteria', () {
      for (final l in loterias) {
        for (var k = l.minMarcadas; k <= l.maxGerar; k++) {
          final d = sortear(k, loteria: l);
          expect(d.length, k);
          expect(d.toSet().length, k);
          expect(d.every((n) => n >= 1 && n <= l.maior), isTrue);
        }
      }
    });
    test('preços e chances (tabela da Caixa)', () {
      expect(megaSena.preco(7), 42);
      expect(quina.preco(5), 3);
      expect(quina.preco(6), 18);
      expect(lotofacil.preco(15), 3.5);
      expect(lotofacil.preco(16), 56);
      expect(quina.umEmPrincipal(5), 24040016);
      expect(lotofacil.umEmPrincipal(15), 3268760);
      expect(lotofacil.umEmPrincipal(20), 211);
    });
    test('padrões da Lotofácil', () {
      final de1a15 = [for (var i = 1; i <= 15; i++) i];
      expect(
        analisar(de1a15, loteria: lotofacil).padroes,
        containsAll([Padrao.sequencia, Padrao.linhaCheia]),
      );
      // 13 ímpares + 2 pares
      expect(
        analisar([
          1, 2, 3, 4, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, //
        ], loteria: lotofacil).padroes,
        contains(Padrao.desequilibrio),
      );
      // números de 1 a 25 não contam como "datas" na Lotofácil
      expect(
        analisar(de1a15, loteria: lotofacil).padroes,
        isNot(contains(Padrao.datas)),
      );
    });
    test('Quina usa o volante de 10 colunas', () {
      expect(
        analisar([3, 13, 23, 33, 77], loteria: quina).padroes,
        contains(Padrao.coluna),
      );
    });
    test('filtro calibrado: a maioria dos jogos aleatórios passa', () {
      final r = Random(11);
      for (final l in [quina, lotofacil]) {
        for (var k = l.minMarcadas; k <= l.maxGerar; k++) {
          var limpos = 0;
          const n = 4000;
          for (var i = 0; i < n; i++) {
            if (analisar(
              sortear(k, loteria: l, rng: r),
              loteria: l,
            ).limpo) {
              limpos++;
            }
          }
          // Nunca recusa demais; na aposta simples, pega uns 5 a 20%.
          final faixa = k == l.minMarcadas
              ? inInclusiveRange(0.80, 0.95)
              : greaterThanOrEqualTo(0.75);
          expect(limpos / n, faixa, reason: '${l.nome} com $k dezenas');
        }
      }
    });
    test('filtro devolve jogo limpo na Lotofácil', () {
      for (var i = 0; i < 100; i++) {
        expect(gerarJogo(15, loteria: lotofacil).analise.limpo, isTrue);
      }
    });
    test('histórico: lê o formato antigo e guarda por loteria', () {
      final h = lerHistorico('[[1,2,3,4,5,6],[1,1,1,1,1,1],"lixo"]');
      expect(h, {
        'megasena': [
          [1, 2, 3, 4, 5, 6],
        ],
      });
      var novo = comNovoJogo(h, quina, [1, 2, 3, 4, 5]);
      novo = comNovoJogo(novo, quina, [1, 2, 3, 4, 5]); // não repete
      expect(novo['quina'], [
        [1, 2, 3, 4, 5],
      ]);
      expect(novo['megasena']!.length, 1);
      expect(lerHistorico('{lixo'), isEmpty);
      expect(lerHistorico('{"quina":[[1,2,3,4,99]]}')['quina'], isEmpty);
    });
  });

  group('Padrões', () {
    test('casos clássicos', () {
      expect(
        analisar([1, 2, 3, 4, 5, 6]).padroes,
        containsAll([Padrao.datas, Padrao.sequencia, Padrao.progressao]),
      );
      expect(
        analisar([5, 10, 15, 20, 25, 30]).padroes,
        containsAll([Padrao.multiplos5, Padrao.progressao]),
      );
      expect(
        analisar([3, 13, 23, 33, 43, 53]).padroes,
        contains(Padrao.coluna),
      );
      expect(
        analisar([41, 43, 45, 47, 49, 52]).padroes,
        contains(Padrao.linha),
      );
      expect(
        analisar([2, 14, 26, 38, 44, 58]).padroes,
        contains(Padrao.paridade),
      );
      expect(
        analisar(
          [4, 19, 22, 23, 28, 37],
          ultimoResultado: [4, 19, 22, 23, 28, 37],
        ).padroes,
        contains(Padrao.repeteUltimo),
      );
    });
    test('jogo do PDF é limpo', () {
      expect(analisar([6, 24, 31, 36, 51, 59]).limpo, isTrue);
    });
    test('taxa de jogos limpos (informativo)', () {
      final r = Random(7);
      var limpos = 0;
      const n = 20000;
      for (var i = 0; i < n; i++) {
        if (analisar(sortear(6, rng: r)).limpo) limpos++;
      }
      // ignore: avoid_print
      print(
        'Jogos de 6 que passam limpos: ${(limpos / n * 100).toStringAsFixed(1)}%',
      );
      expect(limpos / n, inInclusiveRange(0.7, 0.95));
    });
  });

  group('Simulação', () {
    final c = Concurso(
      1,
      '01/01/2026',
      [1, 2, 3, 4, 5, 6],
      {6: 1e6, 5: 1e4, 4: 500},
    );
    test('aposta de 7 que acerta a sena', () {
      final s = simular([1, 2, 3, 4, 5, 6, 7], [c]);
      expect(s.gasto, 42);
      expect(s.premios, {6: 1, 5: 6, 4: 0});
      expect(s.ganho, 1e6 + 6 * 1e4);
    });
    test('quadra simples', () {
      final s = simular([1, 2, 3, 4, 50, 60], [c]);
      expect(s.premios, {6: 0, 5: 0, 4: 1});
      expect(s.saldo, 494);
    });
    test('JSON da Caixa é validado', () {
      expect(
        () => Concurso.fromCaixa({
          'numero': 1,
          'listaDezenas': ['01', '02', '99', '04', '05', '06'],
        }),
        throwsFormatException,
      );
    });
  });

  group('Mersenne Twister (aba Segurança)', () {
    test('saída de referência com semente 5489', () {
      expect(MT19937(5489).next(), 3499211612);
    });
    test('untemper desfaz temper', () {
      final r = Random(1);
      for (var i = 0; i < 1000; i++) {
        final x = r.nextInt(1 << 32);
        expect(MT19937.untemper(MT19937.temper(x)), x);
      }
    });
    test('624 saídas bastam para prever o resto', () {
      final vitima = MT19937(123456789);
      final clone = MT19937.clonar(List.generate(624, (_) => vitima.next()));
      for (var i = 0; i < 2000; i++) {
        expect(clone.next(), vitima.next());
      }
    });
  });

  test('formatação', () {
    expect(reais(232560), r'R$ 232.560,00');
    expect(inteiro(50063860), '50.063.860');
    expect(jogoTexto([6, 24]), '06 - 24');
  });

  testWidgets('app abre e gera um jogo', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MegaLabApp());
    await tester.pumpAndSettle();
    expect(find.text('Marcar um jogo'), findsOneWidget); // abre no Conferir
    await tester.tap(find.text('Gerar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerar jogo da Mega-Sena'));
    await tester.pump();
    expect(find.textContaining('Popularidade'), findsOneWidget);

    // Mais números acima de 31: liga e o jogo diz quantas passaram de 31.
    expect(find.textContaining('a chance de ganhar não'), findsOneWidget);
    await tester.ensureVisible(find.text('Mais números acima de 31'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mais números acima de 31'));
    await tester.pump();
    await tester.ensureVisible(find.text('Gerar jogo da Mega-Sena'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerar jogo da Mega-Sena'));
    await tester.pump();
    expect(find.textContaining('dezenas acima de 31'), findsOneWidget);

    // Lotofácil: 15 dezenas, guarda para conferir.
    await tester.tap(find.text('Lotofácil'));
    await tester.pumpAndSettle();
    expect(find.text('Dezenas: 15  ·  R\$ 3,50'), findsOneWidget);
    await tester.tap(find.text('Gerar jogo da Lotofácil'));
    await tester.pump();
    expect(find.textContaining('1 em 3.268.760'), findsOneWidget);
    await tester.ensureVisible(find.text('Guardar para conferir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar para conferir'));
    await tester.pumpAndSettle();
    expect(find.text('Guardado na aba Conferir (Lotofácil).'), findsOneWidget);
    final meus = await MeusJogos.carregar();
    expect(meus.de(lotofacil).single.length, 15);
    await tester.tap(find.text('Chances'));
    await tester.pumpAndSettle();
    expect(find.text('Chances por aposta'), findsOneWidget);
  });

  group('Apagar dados', () {
    test('conta e apaga histórico e cache', () async {
      SharedPreferences.setMockInitialValues({
        chaveHistorico: '[[1,2,3,4,5,6],[7,8,9,10,11,12]]',
        chaveCacheConcursos: '[{"n":1},{"n":2},{"n":3}]',
      });
      final antes = await lerDadosLocais();
      expect(antes.jogos, 2);
      expect(antes.concursos, 3);
      await apagarDadosLocais();
      expect((await lerDadosLocais()).vazio, isTrue);
    });
    test('dado corrompido conta como vazio', () async {
      SharedPreferences.setMockInitialValues({chaveHistorico: '{lixo'});
      expect((await lerDadosLocais()).jogos, 0);
    });
  });
}

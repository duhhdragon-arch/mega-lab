import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_lab/core/caixa_api.dart';
import 'package:mega_lab/core/dados.dart';
import 'package:mega_lab/core/generator.dart';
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
    await tester.tap(find.text('Gerar jogo'));
    await tester.pump();
    expect(find.textContaining('Popularidade'), findsOneWidget);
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

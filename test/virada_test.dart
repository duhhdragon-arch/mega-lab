import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mega_lab/core/bolao.dart';
import 'package:mega_lab/core/generator.dart';
import 'package:mega_lab/core/loterias.dart';
import 'package:mega_lab/core/meus_jogos.dart';
import 'package:mega_lab/core/odds.dart';
import 'package:mega_lab/core/patterns.dart';
import 'package:mega_lab/core/popularidade.dart';
import 'package:mega_lab/core/rede.dart';
import 'package:mega_lab/core/virada.dart';
import 'package:mega_lab/main.dart';
import 'package:mega_lab/ui/estado.dart';
import 'package:mega_lab/ui/moldura.dart';
import 'package:mega_lab/ui/multidao_tela.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _virada = Proximo(3100, DateTime(2027, 1, 1), 1e9, 2e8, 2e8);

void main() {
  group('Popularidade medida', () {
    test('a média de todos os jogos possíveis é 1', () {
      expect(pesosMega.length, 60);
      // Uma "aposta" de 60 dezenas contém os 50.063.860 jogos.
      expect(vezesAMedia([for (var n = 1; n <= 60; n++) n]), closeTo(1, 0.002));
    });
    test('aposta de 7 = média dos 7 jogos de 6 contidos nela', () {
      const d = [2, 9, 26, 34, 43, 50, 57];
      final partes = [
        for (final fora in d) vezesAMedia([...d]..remove(fora)),
      ];
      expect(vezesAMedia(d), closeTo(partes.reduce((a, b) => a + b) / 7, 1e-9));
    });
    test('datas são mais jogadas que dezenas altas', () {
      expect(vezesDatas, greaterThan(1.3));
      expect(
        vezesAMedia([3, 5, 7, 9, 13, 17]),
        greaterThan(5 * vezesAMedia([30, 40, 41, 50, 52, 55])),
      );
    });
    test('a fila vai de 0 a 100 e bate com jogos ao acaso', () {
      final r = Random(3);
      final filas = [
        for (var i = 0; i < 20000; i++)
          posicaoNaFila(vezesAMedia(sortear(6, rng: r))),
      ];
      for (final p in [10, 25, 50, 75, 90]) {
        final abaixo = filas.where((f) => f <= p).length / filas.length;
        expect(abaixo, closeTo(p / 100, 0.02), reason: '$p%');
      }
      var antes = 0;
      for (var v = 0.0; v < 6; v += 0.01) {
        final f = posicaoNaFila(v);
        expect(f, inInclusiveRange(antes, 100));
        antes = f;
      }
      expect(antes, 100);
    });
    test('desenho no volante conta, mesmo com dezenas esquecidas', () {
      final a = analisar([10, 20, 30, 40, 50, 60]);
      expect(posicaoNaFila(a.vezes!), lessThan(30));
      expect(a.popularidade, greaterThanOrEqualTo(60));
    });
  });

  group('Gerador fora da multidão', () {
    test('fica perto do quarto menos jogado', () {
      final r = Random(5);
      final filas = [
        for (var i = 0; i < 300; i++) gerarJogo(6, rng: r).analise.popularidade,
      ]..sort();
      expect(filas[150], lessThan(20));
      expect(filas.last, lessThan(40)); // o corte sai de uma amostra
    });
    test('nenhuma dezena fica proibida', () {
      final r = Random(8);
      final teto = tetoDeMultidao(6, rng: r);
      final vistas = <int>{};
      for (var i = 0; i < 3000; i++) {
        vistas.addAll(gerarJogo(6, teto: teto, rng: r).dezenas);
      }
      expect(vistas.length, 60);
    });
    test('números da sorte entram sempre, em todas as loterias', () {
      for (final l in loterias) {
        for (var i = 0; i < 30; i++) {
          final d = gerarJogo(
            l.minMarcadas,
            loteria: l,
            fixos: const [7, 13, 22],
          ).dezenas;
          expect(d, containsAll([7, 13, 22]));
          expect(validarJogo(l, d), d);
        }
      }
      final js = gerarJogosBolao(megaSena, 10, 6, fixos: const [7, 13, 22]);
      expect(js.every((j) => j.toSet().containsAll([7, 13, 22])), isTrue);
      expect(js.map((j) => j.join(',')).toSet().length, 10);
    });
    test('números da sorte que já são padrão não travam o gerador', () {
      final j = gerarJogo(6, fixos: const [10, 11, 12]);
      expect(j.dezenas, containsAll([10, 11, 12]));
      expect(j.analise.padroes, {Padrao.sequencia});
    });
  });

  group('Mega da Virada', () {
    test('reconhece pela data, só na Mega', () {
      Proximo em(int mes, int dia) =>
          Proximo(3100, DateTime(2026, mes, dia), 1e9, 0, 0);
      expect(ehVirada(megaSena, em(12, 31)), isTrue);
      expect(ehVirada(megaSena, em(1, 1)), isTrue);
      expect(ehVirada(megaSena, em(12, 30)), isFalse);
      expect(ehVirada(quina, em(12, 31)), isFalse);
    });
    test('contagem até o prazo', () {
      final prazo = prazoVirada(_virada)!;
      String? em(int dia, int h, [int m = 0]) =>
          contagem(prazo, DateTime(2026, 12, dia, h, m));
      expect(em(28, 9), 'Faltam 3 dias para apostar');
      expect(em(28, 23, 59), 'Faltam 3 dias para apostar');
      expect(em(30, 23), 'As apostas acabam amanhã');
      expect(em(31, 12), 'Último dia! Faltam 10 horas');
      expect(em(31, 21, 30), 'Últimos 30 minutos para apostar!');
      expect(em(31, 22), isNull);
    });
    test('parte do prêmio: fórmula = média simulada', () {
      final d = Divisao(0.6);
      expect(d.outros, closeTo(0.6 * 509e6 / totalCombinacoes, 1e-9));
      final r = Random(1);
      var soma = 0.0;
      const n = 200000;
      for (var i = 0; i < n; i++) {
        // Poisson pelo método de Knuth
        var k = 0;
        var p = r.nextDouble();
        final lim = exp(-d.outros);
        while (p > lim) {
          k++;
          p *= r.nextDouble();
        }
        soma += 1 / (1 + k);
      }
      expect(d.parte, closeTo(soma / n, 0.003));
      expect(Divisao(0).parte, 1);
    });
  });

  test('resposta gigante da API é recusada', () async {
    final grande = MockClient(
      (_) async => http.Response('{"a":"${'x' * maxResposta}"}', 200),
    );
    await expectLater(
      pedirJson(grande, 'https://exemplo.invalid/'),
      throwsFormatException,
    );
    final normal = MockClient((_) async => http.Response('{"a":"é"}', 200));
    // Response(String) codifica em latin1 sem charset: manda bytes UTF-8.
    final utf = MockClient(
      (_) async => http.Response.bytes(utf8.encode('{"a":"é"}'), 200),
    );
    expect((await pedirJson(utf, 'https://exemplo.invalid/')).$2, {'a': 'é'});
    await expectLater(
      pedirJson(normal, 'https://exemplo.invalid/'),
      throwsFormatException,
    );
  });

  test('versão da barra de status é a do pubspec', () {
    final v = RegExp(
      r'^version: (\S+)\+',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(versaoApp, v);
  });

  test('mapa: número legível em cima de qualquer cor', () {
    for (final b in Brightness.values) {
      for (var p = 0.4; p < 2.5; p += 0.05) {
        final fundo = corDaMultidao(p, b);
        final x = fundo.computeLuminance();
        final y = tintaSobre(fundo).computeLuminance();
        expect((max(x, y) + 0.05) / (min(x, y) + 0.05), greaterThan(4.5));
      }
    }
  });

  group('Tela', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() {
      proximoDaMega.value = null;
      reiniciarEstado();
    });

    Future<void> abrirApp(WidgetTester t, Size s) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = s;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MegaLabApp());
      await t.pumpAndSettle();
      proximoDaMega.value = _virada;
      await t.pumpAndSettle();
    }

    testWidgets('janela larga: atalhos, vários jogos e guardar todos', (
      t,
    ) async {
      await abrirApp(t, const Size(1360, 800));
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyG);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
      expect(find.text('Mega da Virada · concurso 3100'), findsOneWidget);
      expect(find.textContaining('menos jogado que'), findsOneWidget);
      expect(find.text('Um jogo só de datas'), findsOneWidget);

      for (var i = 0; i < 2; i++) {
        await t.tap(find.byTooltip('Mais: jogos'));
        await t.pumpAndSettle();
      }
      expect(find.text('R\$ 18,00'), findsOneWidget);
      await t.tap(find.text('Gerar 3 jogos da Mega-Sena'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Guardar os 3'));
      await t.pumpAndSettle();
      await t.tap(find.text('Guardar os 3'));
      await t.pumpAndSettle();
      expect((await MeusJogos.carregar()).de(megaSena).length, 3);
      expect(t.takeException(), isNull);
    });

    testWidgets('janela larga: o que abre por cima não cobre o menu', (
      t,
    ) async {
      await abrirApp(t, const Size(1360, 800));
      await t.tap(find.text('Gerar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Números da sorte'));
      await t.pumpAndSettle();
      expect(find.byType(MenuLateral), findsOneWidget);
      expect(find.byType(BarraStatus), findsOneWidget);
      for (final n in ['07', '13', '22', '31']) {
        await t.tap(find.text(n)); // o quarto não entra
      }
      await t.pumpAndSettle();
      expect(find.textContaining('Marcadas: 3'), findsOneWidget);
      await t.tap(find.text('Pronto'));
      await t.pumpAndSettle();
      expect(find.textContaining('07 - 13 - 22'), findsOneWidget);

      // Trocar de tela no menu fecha o que estava aberto por cima.
      await t.tap(find.text('Números da sorte'));
      await t.pumpAndSettle();
      await t.tap(find.text('O que o povo joga'));
      await t.pumpAndSettle();
      expect(find.text('Quanto cada dezena é jogada'), findsOneWidget);
      expect(find.text('Pronto'), findsNothing);
      await t.tap(find.text('40'));
      await t.pumpAndSettle();
      expect(find.textContaining('Dezena 40: 0,7'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    for (final escala in [1.0, 1.69]) {
      testWidgets('celular: gerar e mapa sem estourar (texto ×$escala)', (
        t,
      ) async {
        t.platformDispatcher.textScaleFactorTestValue = escala;
        addTearDown(t.platformDispatcher.clearAllTestValues);
        await abrirApp(t, const Size(360, 780));
        await t.tap(find.text('Gerar'));
        await t.pumpAndSettle();
        pedidoGerar.value++;
        await t.pumpAndSettle();
        final lista = find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first;
        final atalho = find.text('O que o povo joga');
        for (final f in [find.textContaining('Popularidade'), atalho]) {
          await t.scrollUntilVisible(f, 200, scrollable: lista);
        }
        await t.ensureVisible(atalho);
        await t.pumpAndSettle();
        await t.tap(atalho);
        await t.pumpAndSettle();
        expect(find.byType(NavigationBar), findsNothing); // tela inteira
        expect(find.text('Quanto cada dezena é jogada'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  });
}

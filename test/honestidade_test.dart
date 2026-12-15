import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_lab/core/generator.dart';
import 'package:mega_lab/core/golpes.dart';
import 'package:mega_lab/core/honestidade.dart';
import 'package:mega_lab/core/loterias.dart';

void main() {
  test('cauda do qui-quadrado: valores de tabela', () {
    expect(caudaQui2(3.841459, 1), closeTo(0.05, 1e-6));
    expect(caudaQui2(18.307038, 10), closeTo(0.05, 1e-6));
    expect(caudaQui2(77.930524, 59), closeTo(0.05, 1e-6));
    expect(caudaQui2(2, 2), closeTo(exp(-1), 1e-12)); // forma exata: e^(−x/2)
    expect(caudaQui2(50, 2), closeTo(exp(-25), 1e-20));
    expect(caudaQui2(0, 59), 1);
  });

  test('sorteio honesto: só ~5% dos testes dão p < 0,05', () {
    final r = Random(2026);
    for (final l in [megaSena, lotofacil]) {
      var baixos = 0;
      var soma = 0.0;
      const vezes = 600;
      for (var i = 0; i < vezes; i++) {
        final t = testarFrequencia([
          for (var c = 0; c < 300; c++)
            sortear(l.sorteadas, loteria: l, rng: r),
        ], loteria: l);
        if (t.p < 0.05) baixos++;
        soma += t.qui2;
      }
      expect(baixos / vezes, inInclusiveRange(0.02, 0.085), reason: l.nome);
      // Média do qui-quadrado = graus de liberdade: prova o fator de correção.
      expect(soma / vezes, closeTo(l.maior - 1, (l.maior - 1) * 0.04));
    }
  });

  test('viés de módulo é pego com o histórico inteiro', () {
    final r = Random(7);
    for (var i = 0; i < 20; i++) {
      final t = testarFrequencia([
        for (var c = 0; c < 2900; c++) sortearComVies(r),
      ]);
      expect(t.veredito, Veredito.viciado);
    }
  });

  test('golpes: rodada mistura os dois tipos e não repete', () {
    for (var s = 0; s < 200; s++) {
      final c = novaRodada(rng: Random(s));
      expect(c.toSet().length, 8);
      expect(c.where((x) => !x.golpe).length, inInclusiveRange(3, 4));
    }
  });
}

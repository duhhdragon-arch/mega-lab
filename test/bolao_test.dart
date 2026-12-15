import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mega_lab/core/bolao.dart';
import 'package:mega_lab/core/dados.dart';
import 'package:mega_lab/core/loterias.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _segredo = 'ab' * 32;

/// Calculado com hashlib.sha256 do Python sobre o mesmo JSON.
const codigoDeReferencia =
    '2871e4b2548e1db1f55d98c0b54be44aa578d97f7e1b95b53a60ec23de2309c0';

Bolao _bolao({
  List<List<int>>? jogos,
  List<Participante>? pessoas,
  int concurso = 3100,
  String? segredo,
}) => Bolao(
  loteria: megaSena,
  concurso: concurso,
  jogos:
      jogos ??
      [
        [1, 12, 23, 34, 45, 56],
        [2, 13, 24, 35, 46, 57],
      ],
  participantes:
      pessoas ?? const [Participante('Ana', 2), Participante('Zé', 1)],
  segredo: segredo ?? _segredo,
);

void main() {
  group('Compromisso', () {
    test('ida e volta: lista revelada bate com o código', () {
      final b = _bolao();
      final lida = lerLista('Segue a lista, pessoal!\r\n${b.mensagemLista}\n');
      expect(lida.codigo, lerCodigo(b.mensagemCodigo));
    });
    test('SHA-256 do conteúdo, conferido fora do app (Python hashlib)', () {
      expect(_bolao().codigo, codigoDeReferencia);
    });
    test('qualquer mudança muda o código', () {
      final base = _bolao().codigo;
      final outros = [
        _bolao(concurso: 3101),
        _bolao(segredo: 'ac' * 32),
        _bolao(
          jogos: [
            [1, 12, 23, 34, 45, 57],
            [2, 13, 24, 35, 46, 57],
          ],
        ),
        _bolao(pessoas: const [Participante('Ana', 1), Participante('Zé', 2)]),
        _bolao(pessoas: const [Participante('Ana', 2), Participante('Ze', 1)]),
      ].map((b) => b.codigo).toSet();
      expect(outros.length, 5);
      expect(outros, isNot(contains(base)));
    });
    test('segredos são novos a cada bolão', () {
      expect({for (var i = 0; i < 50; i++) novoSegredo()}.length, 50);
      expect(novoSegredo(), matches(RegExp(r'^[0-9a-f]{64}$')));
    });
    test('a mensagem do código não vaza nada e a lista não traz o código', () {
      final b = _bolao();
      expect(b.mensagemCodigo, isNot(contains(_segredo)));
      expect(b.mensagemCodigo, isNot(contains('Ana')));
      expect(b.mensagemCodigo, isNot(contains('12 23')));
      expect(b.mensagemLista, isNot(contains(b.codigo)));
    });
    test('colar a lista no campo do código é recusado', () {
      expect(() => lerCodigo(_bolao().mensagemLista), throwsFormatException);
    });
    test('código ausente, cortado ou ambíguo é recusado', () {
      expect(() => lerCodigo('oi'), throwsFormatException);
      expect(() => lerCodigo('a' * 63), throwsFormatException);
      expect(() => lerCodigo('a' * 65), throwsFormatException);
      expect(() => lerCodigo('${'a' * 64} ${'b' * 64}'), throwsFormatException);
    });
  });

  group('Entrada não confiável', () {
    test('lista adulterada ou incompleta', () {
      final m = _bolao().mensagemLista;
      for (final ruim in [
        '',
        m.replaceFirst('Segredo', 'x'),
        m.replaceFirst('Mega-Sena', 'Outra'),
        m.replaceFirst('01 12', '01 99'),
        m.replaceFirst('01 12', '12 12'),
        m.replaceFirst('2 x Ana', '0 x Ana'),
        m.replaceFirst('2 x Ana', 'Ana'),
        '$m\nConcurso: 1',
      ]) {
        expect(() => lerLista(ruim), throwsFormatException, reason: ruim);
      }
    });
    test('nome não injeta linha nem esconde caracteres', () {
      expect(limparNome('Ana\nCota: 9 x Eu'), 'Ana Cota: 9 x Eu');
      expect(limparNome(' Zé\u202Eabc\u200B '), 'Zé abc');
      expect(limparNome('*Bia*'), 'Bia');
      expect(limparNome(' \n '), isNull);
      expect(limparNome('a' * 41), isNull);
      expect(
        () => _bolao(pessoas: const [Participante('Ana\nX', 1)]),
        throwsFormatException,
      );
    });
    test('nome repetido é recusado', () {
      expect(
        () => _bolao(
          pessoas: const [Participante('Ana', 1), Participante('ana', 1)],
        ),
        throwsFormatException,
      );
    });
  });

  group('Jogos espalhados', () {
    test('Mega: 50 jogos sem repetir quadra entre si', () {
      final js = gerarJogosBolao(megaSena, 50, 6, rng: Random(1));
      expect(js.length, 50);
      for (var i = 0; i < js.length; i++) {
        expect(maiorRepeticao(js[i], js.sublist(0, i)), lessThanOrEqualTo(3));
      }
    });
    test('caso impossível termina (Lotofácil com 20 dezenas)', () {
      final js = gerarJogosBolao(lotofacil, 10, 20, rng: Random(1));
      expect(js.length, 10);
      expect(js.every((j) => validarJogo(lotofacil, j) != null), isTrue);
    });
  });

  group('Dinheiro', () {
    test('cota arredonda para cima e cobre a aposta', () {
      final b = _bolao(
        pessoas: const [Participante('Ana', 5), Participante('Zé', 2)],
      );
      expect(b.custoCentavos, 1200);
      expect(b.cotaCentavos, 172);
      expect(b.cotaCentavos * b.totalCotas, greaterThanOrEqualTo(1200));
    });
    test('rateio fecha no centavo', () {
      final r = Resultado(
        megaSena,
        3100,
        '',
        [1, 12, 23, 34, 5, 6],
        {4: 1000.0},
        false,
      );
      final x = ratear(_bolao(), r);
      expect(x.total, 100000);
      expect(x.partes, [66666, 33333]);
      expect(x.sobra, 1);
      expect(() => ratear(_bolao(concurso: 1), r), throwsArgumentError);
    });
  });

  test('guarda, recarrega, ignora estragado e apaga', () async {
    SharedPreferences.setMockInitialValues({});
    final b = _bolao();
    await (await Boloes.carregar()).adicionar(b);
    final lidos = await Boloes.carregar();
    expect(lidos.lista.single.codigo, b.codigo);
    expect((await lerDadosLocais()).boloes, 1);
    await lidos.remover(b);
    expect((await Boloes.carregar()).lista, isEmpty);

    SharedPreferences.setMockInitialValues({chaveBoloes: '[{"l":"x"},7]'});
    expect((await Boloes.carregar()).lista, isEmpty);
  });
}

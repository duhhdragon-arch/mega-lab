import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mega_lab/core/bolao.dart';
import 'package:mega_lab/core/caixa_api.dart';
import 'package:mega_lab/core/dados.dart';
import 'package:mega_lab/core/generator.dart';
import 'package:mega_lab/core/loterias.dart';
import 'package:mega_lab/main.dart';
import 'package:mega_lab/ui/bolao_tela.dart';
import 'package:mega_lab/ui/golpes_tela.dart';
import 'package:mega_lab/ui/honestidade_tela.dart';
import 'package:mega_lab/ui/moldura.dart';
import 'package:mega_lab/ui/seguranca_tab.dart';
import 'package:mega_lab/ui/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Caixa de mentira: concursos 1 a 3000, sorteados com semente fixa.
http.Client _caixa() => MockClient(_responder);

Future<http.Response> _responder(http.Request req) async {
  final n = int.tryParse(req.url.pathSegments.last) ?? 3000;
  return http.Response(
    jsonEncode({
      'numero': n,
      'dataApuracao': '13/12/2026',
      'acumulado': true,
      'listaDezenas': [for (final d in sortear(6, rng: Random(n))) '$d'],
      'listaRateioPremio': [
        {'descricaoFaixa': '4 acertos', 'faixa': 3, 'valorPremio': 900.0},
      ],
    }),
    200,
  );
}

Future<void> _semEspera(Duration _) async {}

/// Celular pequeno (360×780), com ou sem letra grande.
Future<void> _montar(WidgetTester t, Widget tela, double escala) async {
  t.view.physicalSize = const Size(360 * 3, 780 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      builder: (context, filho) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(escala)),
        child: filho!,
      ),
      home: tela,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tocar(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(
    f,
    150,
    scrollable: find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  String? copiado;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    copiado = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'Clipboard.setData') {
            copiado = (c.arguments as Map)['text'] as String;
          }
          return null;
        });
  });

  for (final escala in [1.0, 1.69]) {
    testWidgets('bolão: cria, copia e guarda (texto ×$escala)', (t) async {
      await _montar(t, BolaoTela(api: LoteriasApi(_caixa())), escala);
      await _tocar(t, find.text('Criar bolão'));
      expect(find.text('3001'), findsOneWidget); // próximo concurso
      for (final nome in ['Ana', 'Zé']) {
        final campo = find.widgetWithText(TextField, 'Nome ou apelido');
        await t.scrollUntilVisible(
          campo,
          150,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await t.enterText(campo, nome);
        await t.pumpAndSettle();
        await _tocar(t, find.byTooltip('Adicionar pessoa'));
      }
      await _tocar(t, find.byTooltip('Mais: cotas de Ana'));
      await _tocar(t, find.text('Sortear jogos e fechar'));
      await t.tap(find.text('Fechar bolão'));
      await t.pumpAndSettle();

      final b = (await Boloes.carregar()).lista.single;
      expect(b.concurso, 3001);
      expect(b.jogos.length, 5);
      expect(b.totalCotas, 3);
      await _tocar(t, find.text('Copiar código'));
      expect(lerCodigo(copiado!), b.codigo);
      await _tocar(t, find.text('Copiar lista'));
      expect(lerLista(copiado!).codigo, b.codigo);
      await _tocar(t, find.text('Conferir resultado'));
      expect(find.textContaining('ainda não foi sorteado'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('conferir recebido (texto ×$escala)', (t) async {
      final b = Bolao(
        loteria: megaSena,
        concurso: 3001,
        jogos: gerarJogosBolao(megaSena, 2, 6),
        participantes: const [Participante('Ana', 2), Participante('Zé', 1)],
      );
      await _montar(t, BolaoTela(api: LoteriasApi(_caixa())), escala);
      await _tocar(t, find.text('Conferir um que recebi'));
      Future<void> conferir(String codigo, String lista) async {
        await t.drag(find.byType(ListView).last, const Offset(0, 3000));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).first, codigo);
        await t.enterText(find.byType(TextField).last, lista);
        await _tocar(t, find.text('Conferir'));
      }

      await conferir(b.mensagemCodigo, b.mensagemLista);
      expect(find.text('A lista é a mesma'), findsOneWidget);
      await conferir(
        b.mensagemCodigo,
        b.mensagemLista.replaceFirst('1 x Zé', '9 x Zé'),
      );
      expect(find.text('A lista NÃO bate'), findsOneWidget);
      expect(find.text('A lista é a mesma'), findsNothing);
      await conferir(b.mensagemLista, b.mensagemLista);
      expect(find.text('Não deu para ler'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('golpes: joga a rodada inteira (texto ×$escala)', (t) async {
      await _montar(t, const GolpesTela(), escala);
      for (var i = 0; i < 8; i++) {
        await _tocar(t, find.text('É golpe'));
        await _tocar(t, find.text(i == 7 ? 'Ver resultado' : 'Próxima'));
      }
      // "Golpe" em tudo acerta só os golpes: 4 ou 5 de 8.
      expect(find.textContaining(RegExp(r'^[45] de 8$')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('honestidade: pega o viciado (texto ×$escala)', (t) async {
      await _montar(
        t,
        HonestidadeTela(api: CaixaApi(_caixa(), _semEspera)),
        escala,
      );
      await _tocar(t, find.text('Todos'));
      await _tocar(t, find.text('Testar os concursos'));
      expect(find.text('Não parece acaso'), findsNothing);
      await _tocar(t, find.text('Viciado'));
      expect(find.text('Não parece acaso'), findsOneWidget);
      await _tocar(t, find.text('Ver em tabela'));
      expect(find.textContaining('60: '), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  test('cache de concursos estragado é baixado de novo', () async {
    for (final raw in [
      '{lixo',
      '[7,{"n":2999,"d":"","z":[1,2,3,4,5,99],"p":{}}]',
    ]) {
      SharedPreferences.setMockInitialValues({chaveCacheConcursos: raw});
      final cs = await CaixaApi(_caixa(), _semEspera).ultimos(3);
      expect(cs.map((c) => c.numero), [2998, 2999, 3000]);
      expect(cs[1].dezenas, sortear(6, rng: Random(2999)));
    }
  });

  group('limite de pedidos da Caixa (429)', () {
    test('espera, continua e mantém o ritmo', () async {
      var pedidos = 0, bloqueios = 0;
      final esperas = <Duration>[];
      final api = CaixaApi(
        MockClient((r) async {
          pedidos++;
          if (pedidos >= 120 && bloqueios < 6) {
            bloqueios++;
            return http.Response('<html>', 429);
          }
          return _responder(r);
        }),
        (d) async => esperas.add(d),
      );
      final textos = <String>[];
      final cs = await api.ultimos(200, progresso: textos.add);
      expect(cs.length, 200);
      expect(textos.any((t) => t.contains('pediu uma pausa')), isTrue);
      expect(esperas.where((d) => d.inSeconds >= 15), hasLength(6));
      // Depois da rajada inicial de 80, uma pausa por lote.
      expect(esperas.where((d) => d.inSeconds < 15).length, 30);
    });

    test('bloqueio sem fim: desiste, explica e guarda o que baixou', () async {
      var pedidos = 0;
      Future<http.Response> limitado(http.Request r) async =>
          ++pedidos > 41 ? http.Response('<html>', 429) : _responder(r);
      await expectLater(
        CaixaApi(MockClient(limitado), _semEspera).ultimos(100),
        throwsA(
          isA<FalhaCaixa>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('limitando'),
          ),
        ),
      );
      expect((await lerDadosLocais()).concursos, 41);
    });

    test('tela fechada interrompe o download', () async {
      var n = 0;
      await expectLater(
        CaixaApi(_caixa(), _semEspera).ultimos(200, continuar: () => ++n < 3),
        throwsA(isA<FalhaCaixa>()),
      );
      expect((await lerDadosLocais()).concursos, 9); // 1 + 2 lotes de 4
    });
  });

  for (final escala in [1.0, 1.69]) {
    testWidgets('espião: acerta o comum, erra o seguro (×$escala)', (t) async {
      await _montar(t, const Scaffold(body: SegurancaTab()), escala);
      await _tocar(t, find.text('1. Espionar 624 números'));
      await _tocar(t, find.text('2. Fazer os sorteios'));
      await t.scrollUntilVisible(find.text('O espião acertou tudo'), 150);
      await t.drag(find.byType(ListView), const Offset(0, 3000));
      await t.pumpAndSettle();
      await _tocar(t, find.text('Seguro'));
      await _tocar(t, find.text('1. Espionar 624 números'));
      await _tocar(t, find.text('2. Fazer os sorteios'));
      await t.scrollUntilVisible(
        find.text('O espião não conseguiu prever'),
        150,
      );
      expect(t.takeException(), isNull);
    });
  }

  test('tema: texto com contraste AA (4,5:1) em todas as cores', () {
    double contraste(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return (max(x, y) + 0.05) / (min(x, y) + 0.05);
    }

    for (final l in loterias) {
      for (final b in Brightness.values) {
        final cs = temaDe(corDa(l), b).colorScheme;
        for (final (nome, fundo, texto) in [
          ('primary', cs.primary, cs.onPrimary),
          ('primaryContainer', cs.primaryContainer, cs.onPrimaryContainer),
          ('tertiary', cs.tertiary, cs.onTertiary),
          ('tertiaryContainer', cs.tertiaryContainer, cs.onSurface),
          ('errorContainer', cs.errorContainer, cs.onErrorContainer),
          ('secondaryContainer', cs.secondaryContainer, cs.onSurface),
        ]) {
          expect(
            contraste(fundo, texto),
            greaterThanOrEqualTo(4.5),
            reason: '${l.nome} ${b.name} $nome',
          );
        }
      }
    }
  });

  testWidgets('janela larga usa menu lateral e mantém a aba', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(500, 900);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MegaLabApp());
    await t.pumpAndSettle();
    await t.tap(find.text('Gerar'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Gerar jogo da Mega-Sena'));
    await t.tap(find.text('Gerar jogo da Mega-Sena'));
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    t.view.physicalSize = const Size(1200, 900);
    await t.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.textContaining('Popularidade'), findsOneWidget);
    // Os painéis ocupam a janela toda, do menu até a borda, em qualquer
    // largura.
    for (final w in [840.0, 1200.0, 1920.0]) {
      t.view.physicalSize = Size(w, 900);
      await t.pumpAndSettle();
      Rect quadro(Finder dentro) => t.getRect(
        find.ancestor(of: dentro, matching: find.byType(Card)).first,
      );
      final menu = t.getRect(find.byType(MenuLateral));
      final opcoes = quadro(find.text('Quantidade de jogos'));
      final jogo = quadro(find.textContaining('Popularidade'));
      expect(opcoes.left - menu.right, 24, reason: '$w');
      expect(w - jogo.right, inInclusiveRange(16, 24), reason: '$w');
    }
    expect(t.takeException(), isNull);
  });
}

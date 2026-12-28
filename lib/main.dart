import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/dados.dart';
import 'core/loterias.dart';
import 'ui/abertura_estudio.dart';
import 'ui/bolao_tela.dart';
import 'ui/chances_tab.dart';
import 'ui/conferir_tab.dart';
import 'ui/estado.dart';
import 'ui/gerar_tab.dart';
import 'ui/moldura.dart';
import 'ui/multidao_tela.dart';
import 'ui/pecas.dart';
import 'ui/seguranca_tab.dart';
import 'ui/simular_tab.dart';
import 'ui/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final prefs = await SharedPreferences.getInstance();
    letraGrande.value = prefs.getBool(chaveLetraGrande) ?? false;
  } catch (_) {}
  runApp(const MegaLabApp());
}

/// Último jogo gerado, compartilhado entre as abas Gerar e Simular.
final ValueNotifier<List<int>?> jogoAtual = ValueNotifier(null);

/// Aumenta todo o texto do app (por cima do tamanho escolhido no celular).
final ValueNotifier<bool> letraGrande = ValueNotifier(false);
const escalaLetraGrande = 1.3;

class MegaLabApp extends StatelessWidget {
  const MegaLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mega Lab',
      debugShowCheckedModeBanner: false,
      theme: temaDe(corDa(megaSena), Brightness.light),
      darkTheme: temaDe(corDa(megaSena), Brightness.dark),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => ValueListenableBuilder<bool>(
        valueListenable: letraGrande,
        builder: (context, grande, _) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(
                mq.textScaler.scale(1) * (grande ? escalaLetraGrande : 1),
              ),
            ),
            child: child!,
          );
        },
      ),
      // Quem desliga as animações no sistema entra direto no app.
      home: Builder(
        builder: (context) => MediaQuery.disableAnimationsOf(context)
            ? const Home()
            : AberturaEstudio(proxima: (_) => const Home()),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  /// Tela à mostra (índice de [_itens]). É um ValueNotifier porque o conteúdo
  /// vive dentro de outro Navigator, que não refaz com o setState daqui.
  final _aba = ValueNotifier(0);

  /// Muda ao apagar os dados: as abas são recriadas do zero.
  final _geracao = ValueNotifier(0);
  final _nav = GlobalKey<NavigatorState>();

  static const _itens = [
    ItemMenu(Icons.fact_check_outlined, Icons.fact_check, 'Conferir', 'Jogar'),
    ItemMenu(Icons.casino_outlined, Icons.casino, 'Gerar'),
    ItemMenu(Icons.history, Icons.history, 'Simular', 'Estatística'),
    ItemMenu(Icons.percent, Icons.percent, 'Chances'),
    ItemMenu(Icons.shield_outlined, Icons.shield, 'Segurança', 'Laboratório'),
    // Só no menu da janela larga; no celular, abrem pela aba Gerar.
    ItemMenu(Icons.groups_outlined, Icons.groups, 'Bolão'),
    ItemMenu(Icons.grid_on_outlined, Icons.grid_on, 'O que o povo joga'),
  ];
  static const _abasCelular = 5;
  static const _ordemMenu = [0, 1, 5, 2, 3, 6, 4];

  @override
  void dispose() {
    _aba.dispose();
    _geracao.dispose();
    super.dispose();
  }

  void _ir(int i) {
    _nav.currentState?.popUntil((r) => r.isFirst);
    _aba.value = i;
  }

  /// Ctrl+1 a Ctrl+7 trocam de tela, Ctrl+G gera, F5 atualiza.
  late final _atalhos = <ShortcutActivator, VoidCallback>{
    for (final (pos, i) in _ordemMenu.indexed)
      SingleActivator(
        LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + pos),
        control: true,
      ): () =>
          _ir(i),
    const SingleActivator(LogicalKeyboardKey.keyG, control: true): () {
      _ir(1);
      pedidoGerar.value++;
    },
    const SingleActivator(LogicalKeyboardKey.f5): () {
      _ir(0);
      pedidoAtualizar.value++;
    },
  };

  Future<void> _apagarDados() async {
    final d = await lerDadosLocais();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Apagar dados do app?'),
        content: Text(
          d.vazio
              ? 'Não há nada guardado neste aparelho.'
              : 'Vai apagar:\n'
                    '• ${d.jogos} jogo(s) do histórico\n'
                    '• ${d.concursos} concurso(s) da Caixa guardados\n'
                    '• ${d.conferir} jogo(s) guardado(s) para conferir\n'
                    '• ${d.boloes} bolão(ões), com o segredo de cada um\n\n'
                    'Os concursos são baixados de novo na próxima simulação. '
                    'Não dá para desfazer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          if (!d.vazio)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apagar'),
            ),
        ],
      ),
    );
    if (ok != true) return;
    await apagarDadosLocais();
    jogoAtual.value = null;
    letraGrande.value = false;
    reiniciarEstado(); // as abas voltam para a Mega
    if (!mounted) return;
    _geracao.value++;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Dados apagados')));
  }

  @override
  Widget build(BuildContext context) {
    // Nas telas Conferir e Gerar, o programa pega a cor da loteria escolhida
    // nelas; as outras são só da Mega-Sena. AnimatedTheme faz a troca de cor
    // suave.
    final brilho = Theme.of(context).brightness;
    return ListenableBuilder(
      listenable: Listenable.merge([_aba, loteriaNaTela, loteriaNoGerar]),
      builder: (context, _) {
        final l = switch (_aba.value) {
          0 => loteriaNaTela.value,
          1 => loteriaNoGerar.value,
          _ => megaSena,
        };
        return AnimatedTheme(
          data: temaDe(corDa(l), brilho, mesa: ehMesa(context)),
          child: CallbackShortcuts(
            bindings: _atalhos,
            child: Focus(
              autofocus: true,
              child: Builder(builder: (context) => _tela(context, corDa(l))),
            ),
          ),
        );
      },
    );
  }

  Widget _menu([Color? cor]) => PopupMenuButton<String>(
    tooltip: 'Mais opções',
    icon: Icon(Icons.more_vert, color: cor),
    onSelected: (v) async {
      if (v == 'apagar') _apagarDados();
      if (v == 'letra') {
        letraGrande.value = !letraGrande.value;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(chaveLetraGrande, letraGrande.value);
      }
    },
    itemBuilder: (_) => [
      CheckedPopupMenuItem(
        value: 'letra',
        checked: letraGrande.value,
        child: const Text('Letra grande'),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem(
        value: 'apagar',
        child: ListTile(
          leading: Icon(Icons.delete_outline),
          title: Text('Apagar dados do app'),
          contentPadding: EdgeInsets.zero,
        ),
      ),
    ],
  );

  /// As telas, dentro de um Navigator próprio: na janela larga, o que abre por
  /// cima (um bolão, o volante) fica aqui, com o menu e a barra à vista.
  Widget _conteudo() => NavigatorPopHandler(
    onPopWithResult: (_) => _nav.currentState?.maybePop(),
    child: Navigator(
      key: _nav,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([_aba, _geracao]),
          builder: (_, _) => IndexedStack(
            key: ValueKey(_geracao.value),
            index: _aba.value,
            children: [
              const ConferirTab(),
              GerarTab(jogoAtual: jogoAtual),
              SimularTab(jogoAtual: jogoAtual),
              const ChancesTab(),
              const SegurancaTab(),
              // Refeita a cada visita: o bolão também pode ser aberto pela
              // aba Gerar, e duas cópias da lista se atropelariam ao salvar.
              if (_aba.value == 5) const BolaoTela() else const SizedBox(),
              if (_aba.value == 6) const MultidaoTela() else const SizedBox(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _tela(BuildContext context, Color cor) {
    final mesa = ehMesa(context);
    // A estrutura é a mesma nos dois formatos, para as abas não perderem o
    // estado quando a janela muda de tamanho.
    return Scaffold(
      appBar: mesa
          ? null
          : AppBar(title: const Text('Mega Lab'), actions: [_menu()]),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mesa)
                    MenuLateral(
                      itens: _itens,
                      ordem: _ordemMenu,
                      atual: _aba.value,
                      onIr: _ir,
                      opcoes: _menu(Colors.white70),
                      cor: cor,
                    ),
                  Expanded(key: const ValueKey('abas'), child: _conteudo()),
                ],
              ),
            ),
            if (mesa) const BarraStatus(),
          ],
        ),
      ),
      bottomNavigationBar: mesa
          ? null
          : NavigationBar(
              // Bolão e o mapa ficam dentro de Gerar no celular.
              selectedIndex: _aba.value < _abasCelular ? _aba.value : 1,
              onDestinationSelected: _ir,
              destinations: [
                for (final it in _itens.take(_abasCelular))
                  NavigationDestination(
                    icon: Icon(it.icone),
                    selectedIcon: Icon(it.cheio),
                    label: it.nome,
                  ),
              ],
            ),
    );
  }
}

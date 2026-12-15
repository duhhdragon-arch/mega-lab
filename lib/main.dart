import 'package:flutter/material.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/dados.dart';
import 'core/loterias.dart';
import 'ui/chances_tab.dart';
import 'ui/conferir_tab.dart';
import 'ui/estado.dart';
import 'ui/gerar_tab.dart';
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
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  var _aba = 0;

  /// Muda ao apagar os dados: as abas são recriadas do zero.
  var _geracao = 0;

  static const _larguraMenu = 232.0;
  static const _abas = [
    (Icons.fact_check_outlined, Icons.fact_check, 'Conferir'),
    (Icons.casino_outlined, Icons.casino, 'Gerar'),
    (Icons.history, Icons.history, 'Simular'),
    (Icons.percent, Icons.percent, 'Chances'),
    (Icons.shield_outlined, Icons.shield, 'Segurança'),
  ];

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
    setState(() => _geracao++);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Dados apagados')));
  }

  @override
  Widget build(BuildContext context) {
    // Nas abas Conferir e Gerar, o app pega a cor da loteria escolhida
    // nelas; as outras abas são só da Mega-Sena. AnimatedTheme faz a troca
    // de cor suave.
    final brilho = Theme.of(context).brightness;
    return ListenableBuilder(
      listenable: Listenable.merge([loteriaNaTela, loteriaNoGerar]),
      builder: (context, _) {
        final l = switch (_aba) {
          0 => loteriaNaTela.value,
          1 => loteriaNoGerar.value,
          _ => megaSena,
        };
        return AnimatedTheme(
          data: temaDe(corDa(l), brilho),
          child: _tela(context),
        );
      },
    );
  }

  Widget _menu() => PopupMenuButton<String>(
    tooltip: 'Mais opções',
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

  Widget _tela(BuildContext context) {
    // Janela larga (Windows, tablet): menu ao lado, e os dois formam um bloco
    // só no centro, para não sobrar um vão entre eles.
    final larga = MediaQuery.sizeOf(context).width >= 840;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: larga
          ? null
          : AppBar(title: const Text('Mega Lab'), actions: [_menu()]),
      // A estrutura é a mesma nos dois formatos, para as abas não perderem o
      // estado quando a janela muda de tamanho.
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: _larguraMenu + larguraConteudo + 32,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (larga)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 0, 16),
                    child: Card(
                      child: NavigationRail(
                        extended: true,
                        minExtendedWidth: _larguraMenu - 16,
                        backgroundColor: Colors.transparent,
                        selectedIndex: _aba,
                        onDestinationSelected: (i) => setState(() => _aba = i),
                        leading: SizedBox(
                          width: _larguraMenu - 48,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Mega Lab',
                                  style: tt.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              _menu(),
                            ],
                          ),
                        ),
                        destinations: [
                          for (final (icone, cheio, nome) in _abas)
                            NavigationRailDestination(
                              icon: Icon(icone),
                              selectedIcon: Icon(cheio),
                              label: Text(nome),
                            ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  key: const ValueKey('abas'),
                  child: IndexedStack(
                    key: ValueKey(_geracao),
                    index: _aba,
                    children: [
                      const ConferirTab(),
                      GerarTab(jogoAtual: jogoAtual),
                      SimularTab(jogoAtual: jogoAtual),
                      const ChancesTab(),
                      const SegurancaTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: larga
          ? null
          : NavigationBar(
              selectedIndex: _aba,
              onDestinationSelected: (i) => setState(() => _aba = i),
              destinations: [
                for (final (icone, cheio, nome) in _abas)
                  NavigationDestination(
                    icon: Icon(icone),
                    selectedIcon: Icon(cheio),
                    label: nome,
                  ),
              ],
            ),
    );
  }
}

import 'package:flutter/material.dart';

import 'core/dados.dart';
import 'ui/chances_tab.dart';
import 'ui/gerar_tab.dart';
import 'ui/seguranca_tab.dart';
import 'ui/simular_tab.dart';

void main() => runApp(const MegaLabApp());

/// Último jogo gerado, compartilhado entre as abas Gerar e Simular.
final ValueNotifier<List<int>?> jogoAtual = ValueNotifier(null);

class MegaLabApp extends StatelessWidget {
  const MegaLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData tema(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF209869),
        brightness: b,
      ),
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'Mega Lab',
      debugShowCheckedModeBanner: false,
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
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
                    '• ${d.concursos} concurso(s) da Caixa guardados\n\n'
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
    if (!mounted) return;
    setState(() => _geracao++);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Dados apagados')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mega Lab'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Mais opções',
            onSelected: (v) {
              if (v == 'apagar') _apagarDados();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'apagar',
                child: ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text('Apagar dados do app'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          key: ValueKey(_geracao),
          index: _aba,
          children: [
            GerarTab(jogoAtual: jogoAtual),
            SimularTab(jogoAtual: jogoAtual),
            const ChancesTab(),
            const SegurancaTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.casino_outlined),
            label: 'Gerar',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Simular'),
          NavigationDestination(icon: Icon(Icons.percent), label: 'Chances'),
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            label: 'Segurança',
          ),
        ],
      ),
    );
  }
}

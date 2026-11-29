import 'package:flutter/material.dart';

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
              seedColor: const Color(0xFF209869), brightness: b),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mega Lab')),
      body: SafeArea(
        child: IndexedStack(index: _aba, children: [
          GerarTab(jogoAtual: jogoAtual),
          SimularTab(jogoAtual: jogoAtual),
          const ChancesTab(),
          const SegurancaTab(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.casino_outlined), label: 'Gerar'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Simular'),
          NavigationDestination(icon: Icon(Icons.percent), label: 'Chances'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), label: 'Segurança'),
        ],
      ),
    );
  }
}

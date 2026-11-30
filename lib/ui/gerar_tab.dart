import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dados.dart';
import '../core/generator.dart';
import '../core/odds.dart';
import 'bolas.dart';
import 'formato.dart';

class GerarTab extends StatefulWidget {
  final ValueNotifier<List<int>?> jogoAtual;
  const GerarTab({super.key, required this.jogoAtual});
  @override
  State<GerarTab> createState() => _GerarTabState();
}

class _GerarTabState extends State<GerarTab> {
  static const _histKey = chaveHistorico;
  var _k = 6;
  var _filtrar = true;
  JogoGerado? _jogo;
  List<List<int>> _historico = [];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_histKey);
    if (raw == null || !mounted) return;
    setState(
      () => _historico = (jsonDecode(raw) as List)
          .map((e) => (e as List).cast<int>())
          .toList(),
    );
  }

  Future<void> _gerar() async {
    final j = gerarJogo(_k, filtrar: _filtrar);
    setState(() {
      _jogo = j;
      _historico = [j.dezenas, ..._historico].take(20).toList();
    });
    widget.jogoAtual.value = j.dezenas;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_histKey, jsonEncode(_historico));
  }

  void _copiar(List<int> d) {
    Clipboard.setData(ClipboardData(text: jogoTexto(d)));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Jogo copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final j = _jogo;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Dezenas: $_k  ·  ${reais(preco(_k))}', style: tt.titleMedium),
        Slider(
          value: _k.toDouble(),
          min: 6,
          max: 15,
          divisions: 9,
          label: '$_k',
          onChanged: (v) => setState(() => _k = v.round()),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Evitar padrões populares'),
          subtitle: const Text(
            'Não aumenta a chance de ganhar, mas reduz a chance de dividir o prêmio.',
          ),
          value: _filtrar,
          onChanged: (v) => setState(() => _filtrar = v),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _gerar,
          icon: const Icon(Icons.casino),
          label: const Text('Gerar jogo'),
        ),
        if (j != null) ...[
          const SizedBox(height: 24),
          Bolas(j.dezenas),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Popularidade: ${j.analise.popularidade}/100',
                style: tt.titleSmall,
              ),
              IconButton(
                tooltip: 'Copiar',
                onPressed: () => _copiar(j.dezenas),
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
          Text(
            j.analise.limpo
                ? 'Nenhum padrão popular encontrado.'
                : 'Padrões: ${j.analise.padroes.map((p) => p.descricao).join('; ')}',
            textAlign: TextAlign.center,
          ),
          if (_filtrar && j.tentativas > 1)
            Text(
              '${j.tentativas - 1} jogo(s) descartado(s) pelo filtro.',
              textAlign: TextAlign.center,
              style: tt.bodySmall,
            ),
          const SizedBox(height: 8),
          Text(
            'Chance de sena: 1 em ${inteiro(umEm(probAcertos(_jogo!.dezenas.length, 6)))}',
            textAlign: TextAlign.center,
            style: tt.bodySmall,
          ),
        ],
        if (_historico.isNotEmpty) ...[
          const Divider(height: 32),
          Text('Últimos jogos', style: tt.titleMedium),
          for (final h in _historico)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(jogoTexto(h)),
              trailing: IconButton(
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => _copiar(h),
              ),
              onTap: () => widget.jogoAtual.value = h,
            ),
        ],
      ],
    );
  }
}

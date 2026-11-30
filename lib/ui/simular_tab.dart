import 'package:flutter/material.dart';

import '../core/caixa_api.dart';
import '../core/odds.dart';
import '../core/simulation.dart';
import 'bolas.dart';
import 'formato.dart';

class SimularTab extends StatefulWidget {
  final ValueNotifier<List<int>?> jogoAtual;
  const SimularTab({super.key, required this.jogoAtual});
  @override
  State<SimularTab> createState() => _SimularTabState();
}

class _SimularTabState extends State<SimularTab> {
  final _api = CaixaApi();
  final _campo = TextEditingController();
  int? _quantidade = 100; // null = todos
  bool _rodando = false;
  String? _progresso;
  String? _erro;
  Simulacao? _res;

  @override
  void initState() {
    super.initState();
    widget.jogoAtual.addListener(_puxarJogo);
    _puxarJogo();
  }

  @override
  void dispose() {
    widget.jogoAtual.removeListener(_puxarJogo);
    _campo.dispose();
    super.dispose();
  }

  void _puxarJogo() {
    final j = widget.jogoAtual.value;
    if (j != null) _campo.text = j.map(dezena).join(' ');
  }

  /// Lê e valida o jogo digitado (entrada do usuário nunca é confiável).
  List<int>? _lerJogo() {
    final nums =
        RegExp(r'\d+')
            .allMatches(_campo.text)
            .map((m) => int.parse(m.group(0)!))
            .toSet()
            .toList()
          ..sort();
    if (nums.length < minDezenas || nums.length > maxDezenas) return null;
    if (nums.any((n) => n < 1 || n > 60)) return null;
    return nums;
  }

  Future<void> _simular() async {
    final jogo = _lerJogo();
    if (jogo == null) {
      setState(() => _erro = 'Digite de 6 a 20 dezenas diferentes, de 1 a 60.');
      return;
    }
    setState(() {
      _rodando = true;
      _erro = null;
      _res = null;
      _progresso = 'Consultando a Caixa…';
    });
    try {
      final concursos = await _api.ultimos(
        _quantidade,
        progresso: (f, t) =>
            mounted ? setState(() => _progresso = 'Baixando $f de $t…') : null,
      );
      if (mounted) setState(() => _res = simular(jogo, concursos));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    } finally {
      if (mounted) setState(() => _rodando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final r = _res;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('E se eu tivesse jogado isso sempre?', style: tt.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: _campo,
          decoration: const InputDecoration(
            labelText: 'Seu jogo (ex.: 06 24 31 36 51 59)',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        SegmentedButton<int?>(
          segments: const [
            ButtonSegment(value: 100, label: Text('100')),
            ButtonSegment(value: 200, label: Text('200')),
            ButtonSegment(value: 1000, label: Text('1.000')),
            ButtonSegment(value: null, label: Text('Todos')),
          ],
          selected: {_quantidade},
          onSelectionChanged: (s) => setState(() => _quantidade = s.first),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _rodando ? null : _simular,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Simular'),
        ),
        if (_rodando) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
          Text(_progresso ?? '', textAlign: TextAlign.center),
        ],
        if (_erro != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _erro!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (r != null) ...[
          const SizedBox(height: 24),
          _linha('Concursos', inteiro(r.concursos)),
          _linha('Gasto', reais(r.gasto)),
          _linha('Prêmios recebidos', reais(r.ganho)),
          _linha('Saldo', reais(r.saldo), forte: true),
          const Divider(),
          _linha('Senas', '${r.premios[6]}'),
          _linha('Quinas', '${r.premios[5]}'),
          _linha('Quadras', '${r.premios[4]}'),
          if (r.melhor != null) ...[
            const Divider(),
            Text(
              'Melhor concurso: nº ${r.melhor!.numero} (${r.melhor!.data}), '
              '${r.melhorAcertos} acerto(s)',
              style: tt.titleSmall,
            ),
            const SizedBox(height: 8),
            Bolas(
              r.melhor!.dezenas,
              destaque: (_lerJogo() ?? const []).toSet(),
              tamanho: 36,
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Faixa sem ganhador entra como R\$ 0 (a Caixa não publica o valor). '
            'Preço usado: ${reais(preco(_lerJogo()?.length ?? 6))} por concurso, '
            'regra atual aplicada a todo o histórico.',
            style: tt.bodySmall,
          ),
        ],
      ],
    );
  }

  Widget _linha(String a, String b, {bool forte = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(a)),
        Text(
          b,
          style: forte ? const TextStyle(fontWeight: FontWeight.bold) : null,
        ),
      ],
    ),
  );
}

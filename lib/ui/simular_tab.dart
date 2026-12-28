import 'package:flutter/material.dart';

import '../core/caixa_api.dart';
import '../core/odds.dart';
import '../core/simulation.dart';
import 'bolas.dart';
import 'formato.dart';
import 'pecas.dart';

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
        progresso: (texto) {
          if (mounted) setState(() => _progresso = texto);
        },
        continuar: () => mounted,
      );
      if (mounted) setState(() => _res = simular(jogo, concursos));
    } catch (e) {
      if (mounted) setState(() => _erro = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _rodando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final r = _res;
    final formulario = Quadro(
      titulo: 'E se eu tivesse jogado isso sempre?',
      icone: Icons.history,
      children: [
        TextField(
          controller: _campo,
          decoration: const InputDecoration(
            labelText: 'Seu jogo (ex.: 06 24 31 36 51 59)',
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
          showSelectedIcon: false,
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
      ],
    );
    final resposta = [
      if (_erro != null)
        Resposta(boa: false, titulo: 'Não deu para simular', texto: _erro!),
      if (r != null)
        Quadro(
          titulo: 'Resultado',
          icone: Icons.receipt_long_outlined,
          children: [
            LinhaValor('Concursos', inteiro(r.concursos)),
            LinhaValor('Gasto', reais(r.gasto)),
            LinhaValor('Prêmios recebidos', reais(r.ganho)),
            LinhaValor('Saldo', reais(r.saldo), forte: true),
            const Divider(),
            LinhaValor('Senas', '${r.premios[6]}'),
            LinhaValor('Quinas', '${r.premios[5]}'),
            LinhaValor('Quadras', '${r.premios[4]}'),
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
        ),
    ];
    return Pagina(
      titulo: 'Simular',
      descricao: 'O seu jogo nos concursos que já aconteceram',
      ladoEsquerdo: true,
      lado: [formulario],
      principal: resposta.isNotEmpty
          ? resposta
          : const [
              Vazio(
                icone: Icons.history,
                titulo: 'O resultado aparece aqui',
                texto:
                    'Escolha o jogo e quantos concursos, e clique em Simular.',
              ),
            ],
      children: [formulario, ...resposta],
    );
  }
}

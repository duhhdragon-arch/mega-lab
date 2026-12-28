import 'package:flutter/material.dart';

import '../core/loterias.dart';
import 'formato.dart';
import 'pecas.dart';

/// Volante na tela: a pessoa toca nas dezenas (ou digita) e confirma.
/// Devolve o jogo validado, ou null se cancelar.
Future<List<int>?> abrirVolante(
  BuildContext context,
  Loteria l, {
  List<int>? inicial,
}) => _abrir(
  context,
  _Volante(
    l,
    inicial ?? const [],
    titulo: 'Marcar jogo · ${l.nome}',
    minimo: l.minMarcadas,
    maximo: l.maxMarcadas,
  ),
);

/// O mesmo volante, para escolher até [maximo] números da sorte (pode ser
/// nenhum). Devolve null se cancelar.
Future<List<int>?> escolherNumeros(
  BuildContext context,
  Loteria l, {
  required String titulo,
  required int maximo,
  List<int> inicial = const [],
}) => _abrir(
  context,
  _Volante(l, inicial, titulo: titulo, minimo: 0, maximo: maximo),
);

Future<List<int>?> _abrir(BuildContext context, _Volante v) => navegador(
  context,
).push<List<int>>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => v));

class _Volante extends StatefulWidget {
  final Loteria l;
  final List<int> inicial;
  final String titulo;
  final int minimo, maximo;
  const _Volante(
    this.l,
    this.inicial, {
    required this.titulo,
    required this.minimo,
    required this.maximo,
  });
  @override
  State<_Volante> createState() => _VolanteState();
}

class _VolanteState extends State<_Volante> {
  late final Set<int> _marcadas = {...widget.inicial};
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _tocar(int n) {
    setState(() {
      if (!_marcadas.remove(n) && _marcadas.length < widget.maximo) {
        _marcadas.add(n);
      }
    });
  }

  /// "05 12 33..." digitado ou colado: marca o que for válido.
  void _digitado(String s) {
    final nums = RegExp(r'\d+')
        .allMatches(s)
        .map((m) => int.parse(m.group(0)!))
        .where((n) => n >= 1 && n <= widget.l.maior)
        .take(widget.maximo);
    setState(
      () => _marcadas
        ..clear()
        ..addAll(nums),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // _tocar e _digitado só deixam entrar dezena válida e sem repetir.
    final valido = _marcadas.length >= widget.minimo;
    final colunas = l.maior == 25 ? 5 : 10;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // 10 dezenas por linha, como no papel, mesmo em janela larga.
            constraints: const BoxConstraints(maxWidth: 732),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: TextField(
                    controller: _campo,
                    onChanged: _digitado,
                    keyboardType: TextInputType.number,
                    style: tt.titleLarge,
                    decoration: const InputDecoration(
                      labelText: 'Digite as dezenas (ou toque nelas abaixo)',
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Botão o maior possível, sem passar de 64 px.
                      final lado = ((box.maxWidth - 32) / colunas - 6).clamp(
                        30.0,
                        64.0,
                      );
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: SizedBox(
                            width: colunas * (lado + 6),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (var n = 1; n <= l.maior; n++)
                                  SizedBox(
                                    width: lado,
                                    height: lado,
                                    child: Material(
                                      color: _marcadas.contains(n)
                                          ? cs.primary
                                          : cs.surfaceContainerHighest,
                                      shape: const CircleBorder(),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () => _tocar(n),
                                        child: Center(
                                          child: Text(
                                            dezena(n),
                                            style: TextStyle(
                                              fontSize: lado * 0.36,
                                              fontWeight: FontWeight.bold,
                                              color: _marcadas.contains(n)
                                                  ? cs.onPrimary
                                                  : cs.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Marcadas: ${_marcadas.length}  '
                        '(de ${widget.minimo} a ${widget.maximo})',
                        style: tt.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _marcadas.isEmpty
                                  ? null
                                  : () => setState(() {
                                      _marcadas.clear();
                                      _campo.clear();
                                    }),
                              child: const Text('Limpar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                              ),
                              onPressed: valido
                                  ? () => Navigator.pop(
                                      context,
                                      _marcadas.toList()..sort(),
                                    )
                                  : null,
                              child: const Text('Pronto'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

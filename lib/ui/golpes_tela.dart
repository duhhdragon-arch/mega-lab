import 'package:flutter/material.dart';

import '../core/golpes.dart';
import 'pecas.dart';

/// Treino contra golpes: a pessoa decide, o app explica o sinal.
class GolpesTela extends StatefulWidget {
  const GolpesTela({super.key});
  @override
  State<GolpesTela> createState() => _GolpesTelaState();
}

class _GolpesTelaState extends State<GolpesTela> {
  var _casos = novaRodada();
  var _i = 0;
  var _acertos = 0;
  bool? _disseGolpe; // null = ainda não respondeu

  void _responder(bool golpe) => setState(() {
    _disseGolpe = golpe;
    if (golpe == _casos[_i].golpe) _acertos++;
  });

  void _seguir() => setState(() {
    _i++;
    _disseGolpe = null;
  });

  void _denovo() => setState(() {
    _casos = novaRodada();
    _i = 0;
    _acertos = 0;
    _disseGolpe = null;
  });

  @override
  Widget build(BuildContext context) => TelaExtra(
    key: ValueKey(_i), // cada situação começa no topo da página
    titulo: 'Golpe ou verdade?',
    filhos: (context) => _i == _casos.length ? _fim(context) : _caso(context),
  );

  List<Widget> _caso(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final c = _casos[_i];
    final disse = _disseGolpe;
    return [
      LinearProgressIndicator(
        minHeight: 8,
        borderRadius: BorderRadius.circular(8),
        value: (_i + (disse == null ? 0 : 1)) / _casos.length,
      ),
      const SizedBox(height: 8),
      Text(
        'Situação ${_i + 1} de ${_casos.length} · $_acertos acerto(s)',
        style: tt.bodySmall,
      ),
      const SizedBox(height: 16),
      Quadro(
        children: [
          Text(
            c.canal,
            style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            c.texto,
            style: tt.titleLarge?.copyWith(
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      if (disse == null) ...[
        FilledButton.icon(
          onPressed: () => _responder(true),
          icon: const Icon(Icons.report_outlined),
          label: const Text('É golpe'),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => _responder(false),
          icon: const Icon(Icons.thumb_up_outlined),
          label: const Text('É verdade'),
        ),
      ] else ...[
        Resposta(
          boa: disse == c.golpe,
          titulo:
              '${disse == c.golpe ? 'Acertou' : 'Errou'}: '
              '${c.golpe ? 'é golpe' : 'é verdade'}',
          texto: c.explicacao,
        ),
        FilledButton(
          onPressed: _seguir,
          child: Text(_i + 1 == _casos.length ? 'Ver resultado' : 'Próxima'),
        ),
      ],
    ];
  }

  List<Widget> _fim(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return [
      Quadro(
        children: [
          Text(
            '$_acertos de ${_casos.length}',
            style: tt.displayMedium?.copyWith(fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          Text(
            _acertos == _casos.length
                ? 'Gabaritou. Agora passe para alguém da família.'
                : 'Melhor errar aqui do que na vida real. Tente de novo: os '
                      'casos mudam.',
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
      const Quadro(
        titulo: 'Três perguntas que resolvem quase tudo',
        icone: Icons.shield_outlined,
        children: [
          Text(
            '1. Quem procurou quem? Se a "Caixa" procurou você, desconfie.\n'
            '2. Tem que pagar ou passar um código para receber? É golpe.\n'
            '3. Tem pressa? Pare e fale com alguém de confiança.',
          ),
        ],
      ),
      FilledButton.icon(
        onPressed: _denovo,
        icon: const Icon(Icons.replay),
        label: const Text('Jogar de novo'),
      ),
    ];
  }
}

/// Moldura da janela larga: menu lateral e barra de status.
library;

import 'package:flutter/material.dart';

import '../core/loterias.dart';
import '../core/virada.dart';
import 'estado.dart';

/// Igual ao pubspec.yaml (um teste confere).
const versaoApp = '1.1.0';

/// Uma tela do programa. As 5 primeiras são também as abas do celular.
class ItemMenu {
  final IconData icone, cheio;
  final String nome;

  /// Título da seção que começa neste item.
  final String? secao;
  const ItemMenu(this.icone, this.cheio, this.nome, [this.secao]);
}

class MenuLateral extends StatelessWidget {
  final List<ItemMenu> itens;

  /// Ordem em que aparecem (índices de [itens]).
  final List<int> ordem;
  final int atual;
  final ValueChanged<int> onIr;
  final Widget opcoes;
  final Color cor;
  const MenuLateral({
    super.key,
    required this.itens,
    required this.ordem,
    required this.atual,
    required this.onIr,
    required this.opcoes,
    required this.cor,
  });

  static const largura = 224.0;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Material(
      // Sempre escuro, tingido com a cor da loteria: branco por cima passa
      // de 7:1 de contraste nas três cores.
      color: Color.lerp(cor, const Color(0xFF070B0A), 0.78),
      child: SizedBox(
        width: largura,
        child: IconTheme(
          data: const IconThemeData(color: Colors.white70, size: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 8, 12),
                child: Row(
                  children: [
                    const Marca(tamanho: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Mega Lab',
                        style: tt.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    opcoes,
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  primary: false,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final (pos, i) in ordem.indexed) ...[
                      if (itens[i].secao != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
                          child: Text(
                            itens[i].secao!,
                            style: tt.labelMedium?.copyWith(
                              color: Colors.white60,
                            ),
                          ),
                        ),
                      _item(tt, i, pos + 1),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(TextTheme tt, int i, int tecla) {
    final it = itens[i];
    final sel = i == atual;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Tooltip(
        message: 'Ctrl+$tecla',
        waitDuration: const Duration(milliseconds: 700),
        child: Semantics(
          selected: sel,
          button: true,
          child: Material(
            color: sel ? Colors.white.withValues(alpha: 0.14) : null,
            type: sel ? MaterialType.canvas : MaterialType.transparency,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onIr(i),
              hoverColor: Colors.white.withValues(alpha: 0.07),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 22,
                    margin: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: sel ? const Color(0xFFF5BF48) : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    sel ? it.cheio : it.icone,
                    color: sel ? Colors.white : Colors.white70,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      it.nome,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(
                        color: sel ? Colors.white : Colors.white70,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rodapé do programa: situação da Caixa, prazo da Virada e versão.
class BarraStatus extends StatelessWidget {
  const BarraStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final estilo = t.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    return ListenableBuilder(
      listenable: Listenable.merge([caixaRespondeu, proximoDaMega]),
      builder: (context, _) {
        final ok = caixaRespondeu.value;
        final p = proximoDaMega.value;
        final prazo = p == null || !ehVirada(megaSena, p)
            ? null
            : prazoVirada(p);
        final falta = prazo == null ? null : contagem(prazo, DateTime.now());
        return Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            border: Border(top: BorderSide(color: cs.outlineVariant)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Row(
            children: [
              Icon(
                ok == null
                    ? Icons.sync
                    : ok
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                size: 15,
                color: ok == false ? cs.error : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              // Um texto só, para a sobra da linha empurrar a versão ao canto.
              Expanded(
                child: Text(
                  [
                    ok == null
                        ? 'Consultando a Caixa…'
                        : !ok
                        ? 'Sem resposta da Caixa (F5 tenta de novo)'
                        : p == null
                        ? 'Caixa respondendo'
                        : 'Mega-Sena até o concurso ${p.numero - 1}',
                    if (falta != null)
                      'Virada: ${falta[0].toLowerCase()}${falta.substring(1)}',
                  ].join('   ·   '),
                  style: estilo,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 20),
              Text('Mega Lab $versaoApp', style: estilo),
            ],
          ),
        );
      },
    );
  }
}

/// Marca do programa: a bola 6 do ícone do Windows e do Android.
class Marca extends StatelessWidget {
  final double tamanho;
  const Marca({super.key, required this.tamanho});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: tamanho,
      height: tamanho,
      padding: EdgeInsets.all(tamanho * 0.15),
      decoration: BoxDecoration(
        color: const Color(0xFF209869),
        borderRadius: BorderRadius.circular(tamanho * 0.22),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: Padding(
          padding: EdgeInsets.all(2),
          child: FittedBox(
            child: Text(
              '6',
              style: TextStyle(
                color: Color(0xFF14704B),
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

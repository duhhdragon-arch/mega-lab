/// Peças visuais usadas em todas as telas, para o app ter uma cara só.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../core/loterias.dart';
import 'tema.dart';

/// Largura máxima de uma coluna só, para o texto não esticar pela janela toda.
const larguraConteudo = 820.0;

/// Janela de programa (Windows, tablet) ou tela de celular? A altura entra na
/// conta porque celular deitado é largo, mas não cabe menu e barra de status.
bool ehMesa(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width >= 840 && s.height >= 480;
}

/// Conteúdo de uma tela. No celular, uma coluna rolável com [children]. Na
/// janela larga, cabeçalho com [titulo] e, se houver [lado] e [principal],
/// dois painéis que rolam separados.
class Pagina extends StatelessWidget {
  final List<Widget> children;
  final String? titulo, descricao;

  /// Escolha que vale para a tela toda: vai no cabeçalho ou no topo da coluna.
  final Widget? seletor;
  final List<Widget>? lado, principal;
  final bool ladoEsquerdo;

  /// Mostra a seta de voltar no cabeçalho (telas abertas por cima).
  final bool voltar;
  const Pagina({
    super.key,
    this.children = const [],
    this.titulo,
    this.descricao,
    this.seletor,
    this.lado,
    this.principal,
    this.ladoEsquerdo = false,
    this.voltar = false,
  });

  static const _larguraLado = 348.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final mesa = ehMesa(context);
      final margem = mesa ? 24.0 : 16.0;
      if (!mesa || titulo == null) {
        final sobra = max(margem, (box.maxWidth - larguraConteudo) / 2);
        return ListView(
          padding: EdgeInsets.fromLTRB(sobra, 8, sobra, 32),
          children: [
            if (seletor != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: seletor,
              ),
            ...children,
          ],
        );
      }
      Widget coluna(List<Widget> filhos, double esq, double dir) => ListView(
        primary: false,
        padding: EdgeInsets.fromLTRB(esq, 4, dir, 24),
        children: filhos,
      );
      final duas = lado != null && principal != null && box.maxWidth >= 820;
      return Column(
        children: [
          _Cabecalho(titulo!, descricao, seletor, voltar),
          Expanded(
            child: !duas
                ? coluna(
                    children,
                    margem,
                    max(margem, box.maxWidth - margem - larguraConteudo),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ladoEsquerdo)
                        SizedBox(
                          width: _larguraLado + margem,
                          child: coluna(lado!, margem, 0),
                        ),
                      Expanded(
                        child: coluna(
                          principal!,
                          ladoEsquerdo ? 16 : margem,
                          ladoEsquerdo ? margem : 16,
                        ),
                      ),
                      if (!ladoEsquerdo)
                        SizedBox(
                          width: _larguraLado + margem,
                          child: coluna(lado!, 0, margem),
                        ),
                    ],
                  ),
          ),
        ],
      );
    },
  );
}

/// Faixa do topo na janela larga: nome da tela e a escolha da loteria.
class _Cabecalho extends StatelessWidget {
  final String titulo;
  final String? descricao;
  final Widget? seletor;
  final bool voltar;
  const _Cabecalho(this.titulo, this.descricao, this.seletor, this.voltar);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Row(
        children: [
          if (voltar) ...[const BackButton(), const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.textTheme.headlineSmall),
                if (descricao != null)
                  Text(
                    descricao!,
                    style: t.textTheme.bodyMedium?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (seletor != null) ...[
            const SizedBox(width: 24),
            SizedBox(width: 340, child: seletor),
          ],
        ],
      ),
    );
  }
}

/// Barra fina de 0 a 100 (popularidade de um jogo).
class Medidor extends StatelessWidget {
  final int valor;
  const Medidor(this.valor, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      // O número já está escrito ao lado.
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: 6,
          color: cs.surfaceContainerHighest,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: valor.clamp(2, 100) / 100,
            child: Container(color: cs.primary),
          ),
        ),
      ),
    );
  }
}

/// Painel vazio: diz o que vai aparecer ali e como começar.
class Vazio extends StatelessWidget {
  final IconData icone;
  final String titulo, texto;
  const Vazio({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final fraca = t.colorScheme.onSurfaceVariant;
    return Quadro(
      children: [
        const SizedBox(height: 40),
        Icon(icone, size: 44, color: fraca.withValues(alpha: 0.6)),
        const SizedBox(height: 12),
        Text(
          titulo,
          style: t.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          texto,
          style: t.textTheme.bodyMedium?.copyWith(color: fraca),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

/// Quadro com título e ícone: um assunto por quadro.
class Quadro extends StatelessWidget {
  final String? titulo;
  final IconData? icone;
  final List<Widget> children;
  const Quadro({super.key, this.titulo, this.icone, required this.children});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titulo != null) ...[
                Row(
                  children: [
                    if (icone != null) ...[
                      Icon(icone, color: t.colorScheme.primary),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(titulo!, style: t.textTheme.titleMedium),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Nome à esquerda, valor à direita.
class LinhaValor extends StatelessWidget {
  final String nome;
  final String valor;
  final bool forte;
  const LinhaValor(this.nome, this.valor, {super.key, this.forte = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              nome,
              style: TextStyle(color: t.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Text(
              valor,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: forte ? FontWeight.w800 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão que abre outra tela.
class Atalho extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;
  final VoidCallback onTap;
  const Atalho({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icone, color: cs.onPrimaryContainer),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: t.textTheme.titleMedium),
                      Text(
                        texto,
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Faixa de resposta: ícone + texto, para a cor nunca ser o único sinal.
class Resposta extends StatelessWidget {
  final bool boa;
  final String titulo;
  final String texto;
  const Resposta({
    super.key,
    required this.boa,
    required this.titulo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final tinta = boa ? cs.onPrimaryContainer : cs.onErrorContainer;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: boa ? cs.primaryContainer : cs.errorContainer,
          borderRadius: BorderRadius.circular(ehMesa(context) ? 12 : 20),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              boa ? Icons.check_circle : Icons.warning_rounded,
              color: tinta,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: t.textTheme.titleMedium?.copyWith(color: tinta),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    texto,
                    style: t.textTheme.bodyMedium?.copyWith(color: tinta),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EscolhaLoteria extends StatelessWidget {
  final Loteria valor;
  final ValueChanged<Loteria> onMudar;
  const EscolhaLoteria(this.valor, this.onMudar, {super.key});

  @override
  Widget build(BuildContext context) => SegmentedButton<Loteria>(
    expandedInsets: EdgeInsets.zero,
    segments: [
      for (final l in loterias) ButtonSegment(value: l, label: Text(l.nome)),
    ],
    selected: {valor},
    showSelectedIcon: false,
    onSelectionChanged: (s) => onMudar(s.first),
  );
}

/// Menos, número, mais.
class Contador extends StatelessWidget {
  final String nome; // para o leitor de tela
  final int valor, minimo, maximo;
  final ValueChanged<int> onMudar;
  const Contador({
    super.key,
    required this.nome,
    required this.valor,
    this.minimo = 1,
    required this.maximo,
    required this.onMudar,
  });

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Menos: $nome',
        onPressed: valor > minimo ? () => onMudar(valor - 1) : null,
        icon: const Icon(Icons.remove),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 28),
        child: Text(
          '$valor',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      IconButton(
        tooltip: 'Mais: $nome',
        onPressed: valor < maximo ? () => onMudar(valor + 1) : null,
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

/// Tela aberta por cima das abas, com a cor da loteria.
class TelaExtra extends StatelessWidget {
  final String titulo;
  final Loteria loteria;
  final List<Widget> Function(BuildContext) filhos;

  /// Na janela larga, divide a tela em dois painéis (ver [Pagina]). Sem
  /// eles, fica a coluna de [filhos].
  final List<Widget> Function(BuildContext)? principal, lado;
  final String? descricao;
  const TelaExtra({
    super.key,
    required this.titulo,
    this.descricao,
    this.principal,
    this.lado,
    this.loteria = megaSena,
    required this.filhos,
  });

  @override
  Widget build(BuildContext context) => AnimatedTheme(
    data: temaDe(
      corDa(loteria),
      Theme.of(context).brightness,
      mesa: ehMesa(context),
    ),
    child: Builder(
      builder: (context) => ehMesa(context)
          ? Scaffold(
              body: SafeArea(
                child: Pagina(
                  titulo: titulo,
                  descricao: descricao,
                  voltar: Navigator.canPop(context),
                  principal: principal?.call(context),
                  lado: lado?.call(context),
                  children: filhos(context),
                ),
              ),
            )
          : Scaffold(
              appBar: AppBar(title: Text(titulo)),
              body: SafeArea(child: Pagina(children: filhos(context))),
            ),
    ),
  );
}

/// Navegador certo para abrir uma tela: na janela larga, o de dentro (o menu
/// e a barra de status continuam à vista); no celular, o da tela inteira.
NavigatorState navegador(BuildContext context) =>
    Navigator.of(context, rootNavigator: !ehMesa(context));

Future<T?> abrir<T>(BuildContext context, Widget tela) =>
    navegador(context).push<T>(MaterialPageRoute(builder: (_) => tela));

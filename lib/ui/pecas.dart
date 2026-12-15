/// Peças visuais usadas em todas as telas, para o app ter uma cara só.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../core/loterias.dart';
import 'tema.dart';

/// Largura máxima do conteúdo, para o texto não esticar pela janela toda.
const larguraConteudo = 820.0;

/// Coluna rolável, centrada e com largura máxima.
class Pagina extends StatelessWidget {
  final List<Widget> children;
  const Pagina({super.key, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final lado = max(16.0, (box.maxWidth - larguraConteudo) / 2);
      return ListView(
        padding: EdgeInsets.fromLTRB(lado, 8, lado, 32),
        children: children,
      );
    },
  );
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
          borderRadius: BorderRadius.circular(24),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: SegmentedButton<Loteria>(
      segments: [
        for (final l in loterias) ButtonSegment(value: l, label: Text(l.nome)),
      ],
      selected: {valor},
      showSelectedIcon: false,
      onSelectionChanged: (s) => onMudar(s.first),
    ),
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
  const TelaExtra({
    super.key,
    required this.titulo,
    this.loteria = megaSena,
    required this.filhos,
  });

  @override
  Widget build(BuildContext context) => AnimatedTheme(
    data: temaDe(corDa(loteria), Theme.of(context).brightness),
    child: Builder(
      builder: (context) => Scaffold(
        // O título acompanha o conteúdo, em vez de ficar no canto da janela.
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: larguraConteudo + 16),
              child: AppBar(title: Text(titulo)),
            ),
          ),
        ),
        body: SafeArea(child: Pagina(children: filhos(context))),
      ),
    ),
  );
}

Future<T?> abrir<T>(BuildContext context, Widget tela) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => tela));

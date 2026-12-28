import 'package:flutter/material.dart';

import '../core/loterias.dart';
import '../core/meus_jogos.dart';
import '../core/virada.dart';
import 'avisos.dart';
import 'bolas.dart';
import 'formato.dart';
import 'golpes_tela.dart';
import 'ler_bilhete.dart';
import 'estado.dart';
import 'pecas.dart';
import 'volante.dart';
import 'voz.dart';

class ConferirTab extends StatefulWidget {
  final LoteriasApi? api; // para os testes
  const ConferirTab({super.key, this.api});
  @override
  State<ConferirTab> createState() => _ConferirTabState();
}

class _ConferirTabState extends State<ConferirTab> {
  late final LoteriasApi _api = widget.api ?? LoteriasApi();
  final _voz = Voz();
  Loteria _l = megaSena;
  MeusJogos? _meus;
  Resultado? _res;
  final _ultimo = <String, int>{}; // número do último concurso de cada loteria
  bool _carregando = false;
  bool _falando = false;
  String? _erro;
  int _pedido = 0; // descarta resposta atrasada de uma busca antiga

  @override
  void initState() {
    super.initState();
    _lerMeus();
    meusJogosMudaram.addListener(_lerMeus);
    pedidoAtualizar.addListener(_buscar);
    _buscar();
    _voz.aoTerminar = () {
      if (mounted) setState(() => _falando = false);
    };
  }

  /// Lê os jogos guardados (de novo quando a aba Gerar guarda um).
  void _lerMeus() {
    MeusJogos.carregar().then((m) {
      if (mounted) setState(() => _meus = m);
    });
  }

  @override
  void dispose() {
    meusJogosMudaram.removeListener(_lerMeus);
    pedidoAtualizar.removeListener(_buscar);
    _voz.parar();
    _voz.dispose();
    super.dispose();
  }

  Future<void> _buscar([int? concurso]) async {
    final meu = ++_pedido;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final r = await _api.resultado(_l, concurso);
      if (!mounted || meu != _pedido) return;
      caixaRespondeu.value = true;
      setState(() {
        _res = r;
        if (concurso == null || r.numero > (_ultimo[_l.id] ?? 0)) {
          _ultimo[_l.id] = r.numero;
          if (_l == megaSena) proximoDaMega.value = r.proximo;
        }
      });
    } catch (e) {
      if (!mounted || meu != _pedido) return;
      if (_res == null) caixaRespondeu.value = false;
      setState(() => _erro = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted && meu == _pedido) setState(() => _carregando = false);
    }
  }

  void _trocarLoteria(Loteria l) {
    _voz.parar();
    loteriaNaTela.value = l;
    setState(() {
      _l = l;
      _res = null;
      _falando = false;
    });
    _buscar();
  }

  Future<void> _escolherConcurso() async {
    final campo = TextEditingController();
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Qual concurso?'),
        content: TextField(
          controller: campo,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: Theme.of(ctx).textTheme.headlineSmall,
          decoration: const InputDecoration(
            hintText: 'Número que está no bilhete',
          ),
          onSubmitted: (s) => Navigator.pop(ctx, int.tryParse(s.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, int.tryParse(campo.text.trim())),
            child: const Text('Ver'),
          ),
        ],
      ),
    );
    campo.dispose();
    if (n != null && n > 0) _buscar(n);
  }

  Future<void> _marcar() async {
    final j = await abrirVolante(context, _l);
    if (j == null || _meus == null) return;
    await _meus!.adicionar(_l, [j]);
    if (mounted) setState(() {});
  }

  Future<void> _camera() async {
    BilheteConfirmado? b;
    try {
      b = await lerBilheteComCamera(context, _l);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Não consegui ler a foto ($e)')));
      }
      return;
    }
    if (b == null || _meus == null || !mounted) return;
    await _meus!.adicionar(b.loteria, b.jogos);
    if (!mounted) return;
    if (b.loteria != _l) {
      loteriaNaTela.value = b.loteria;
      setState(() => _l = b!.loteria);
    }
    _buscar(b.concurso);
  }

  Future<void> _editar(int i, List<int> jogo) async {
    final j = await abrirVolante(context, _l, inicial: jogo);
    if (j == null || _meus == null) return;
    await _meus!.trocar(_l, i, j);
    if (mounted) setState(() {});
  }

  Future<void> _remover(int i) async {
    await _meus?.remover(_l, i);
    if (mounted) setState(() {});
  }

  Future<void> _removerTodos() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tirar todos os jogos da ${_l.nome}?'),
        content: const Text(
          'Os jogos guardados no app somem. '
          'O bilhete de papel continua valendo, claro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tirar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _meus?.limpar(_l);
      if (mounted) setState(() {});
    }
  }

  String _textoParaFalar(Resultado r, List<Conferencia> cs) {
    final b = StringBuffer(
      '${_l.nome}, concurso ${r.numero}. Números sorteados: '
      '${r.dezenas.join(', ')}. ',
    );
    for (var i = 0; i < cs.length; i++) {
      b.write('Jogo ${i + 1}: ${frase(_l, cs[i])} ');
    }
    if (cs.any((c) => c.ganhou)) {
      b.write('Leve o bilhete numa lotérica para receber. ');
    }
    if (r.proximo != null && r.numero == _ultimo[_l.id]) {
      b.write(fraseProximo(_l, r.proximo!));
    }
    return b.toString().trim();
  }

  Future<void> _falar(String texto) async {
    if (_falando) {
      await _voz.parar();
      if (mounted) setState(() => _falando = false);
      return;
    }
    setState(() => _falando = true);
    final ok = await _voz.falar(texto);
    if (!ok && mounted) {
      setState(() => _falando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não consegui ler em voz. Confira se o celular '
            'tem a voz em português instalada.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final r = _res;
    final jogos = _meus?.de(_l) ?? const <List<int>>[];
    final confs = r == null || r.loteria != _l
        ? const <Conferencia>[]
        : [for (final j in jogos) conferir(r, j)];
    final premiados = confs.where((c) => c.ganhou).length;
    final ultimo = _ultimo[_l.id];

    final ehUltimo =
        !_carregando &&
        _erro == null &&
        r != null &&
        r.loteria == _l &&
        r.numero == ultimo;
    final mesa = ehMesa(context);

    final resultado = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Concurso anterior',
                    iconSize: 32,
                    onPressed: r == null || _carregando || r.numero <= 1
                        ? null
                        : () => _buscar(r.numero - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: _escolherConcurso,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          children: [
                            Text(
                              r == null ? 'Concurso' : 'Concurso ${r.numero}',
                              style: tt.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              r == null
                                  ? 'toque para escolher'
                                  : '${r.data}${r.numero == ultimo ? ' · o mais recente' : ''}',
                              style: tt.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo concurso',
                    iconSize: 32,
                    onPressed: r == null || _carregando || r.numero == ultimo
                        ? null
                        : () => _buscar(r.numero + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_carregando)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                )
              else if (_erro != null)
                Column(
                  children: [
                    Text(
                      _erro!,
                      style: tt.bodyLarge?.copyWith(color: cs.error),
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: () => _buscar(),
                      child: const Text('Tentar de novo'),
                    ),
                  ],
                )
              else if (r != null) ...[
                Bolas(r.dezenas, tamanho: _l.sorteadas > 6 ? 36 : 44),
                if (r.acumulou) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Acumulou: ninguém acertou a faixa principal.',
                    style: tt.bodyMedium,
                  ),
                ],
              ],
              if (ultimo != null && r != null && r.numero != ultimo)
                TextButton(
                  onPressed: () => _buscar(),
                  child: const Text('Voltar para o mais recente'),
                ),
            ],
          ),
        ),
      ),
    );
    final proximo = [
      if (ehUltimo && r.proximo != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _ProximoSorteio(_l, r.proximo!),
        ),
    ];
    final acoes = [
      FilledButton.icon(
        onPressed: _meus == null ? null : _marcar,
        icon: const Icon(Icons.edit),
        label: const Text('Marcar um jogo'),
      ),
      if (temCamera) ...[
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _meus == null ? null : _camera,
          icon: const Icon(Icons.photo_camera),
          label: const Text('Ler o bilhete com a câmera'),
        ),
      ],
      const SizedBox(height: 16),
    ];
    final lista = [
      if (r != null && confs.isNotEmpty) ...[
        _Resumo(
          premiados,
          falando: _falando,
          onOuvir: Voz.disponivel
              ? () => _falar(_textoParaFalar(r, confs))
              : null,
        ),
        for (var i = 0; i < confs.length; i++)
          _CartaoJogo(
            n: i + 1,
            l: _l,
            c: confs[i],
            premio: r.premio,
            onEditar: () => _editar(i, jogos[i]),
            onRemover: () => _remover(i),
          ),
        TextButton.icon(
          onPressed: _removerTodos,
          icon: const Icon(Icons.delete_sweep_outlined),
          label: Text('Tirar todos os jogos da ${_l.nome}'),
        ),
      ] else if (_meus != null && jogos.isEmpty)
        if (mesa)
          const Vazio(
            icone: Icons.confirmation_number_outlined,
            titulo: 'Nenhum jogo guardado',
            texto:
                'Marque o seu jogo ou guarde um da tela Gerar. Depois do '
                'sorteio, é só abrir o programa.',
          )
        else
          Text(
            'Marque o seu jogo${temCamera ? ' ou leia o bilhete' : ''} para conferir. '
            'Ele fica guardado: no próximo sorteio é só abrir o app.',
            style: tt.bodyLarge,
            textAlign: TextAlign.center,
          ),
    ];
    final aviso = [
      if (Avisos.disponivel && (_meus?.total ?? 0) > 0) ...[
        const SizedBox(height: 8),
        const _InterruptorAviso(),
      ],
    ];
    return Pagina(
      titulo: 'Conferir',
      descricao: 'Seus jogos no resultado oficial da Caixa',
      seletor: EscolhaLoteria(_l, _trocarLoteria),
      principal: [resultado, ...lista],
      lado: [...proximo, ...acoes, ...aviso, const _Golpes()],
      children: [
        resultado,
        ...proximo,
        ...acoes,
        ...lista,
        ...aviso,
        const SizedBox(height: 16),
        const _Golpes(),
      ],
    );
  }
}

/// Quantos jogos ganharam, em letra grande, e a leitura em voz.
class _Resumo extends StatelessWidget {
  final int premiados;
  final bool falando;
  final VoidCallback? onOuvir;
  const _Resumo(this.premiados, {required this.falando, this.onOuvir});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final ganhou = premiados > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ganhou ? cs.tertiaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(ehMesa(context) ? 12 : 20),
      ),
      child: Column(
        children: [
          Text(
            !ganhou
                ? 'Nenhum jogo premiado neste concurso.'
                : premiados == 1
                ? 'Você tem 1 jogo premiado!'
                : 'Você tem $premiados jogos premiados!',
            style:
                (ganhou ? t.textTheme.headlineSmall : t.textTheme.titleMedium)
                    ?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: ganhou ? cs.onTertiaryContainer : cs.onSurface,
                    ),
            textAlign: TextAlign.center,
          ),
          if (ganhou) ...[
            const SizedBox(height: 4),
            Text(
              'Leve o bilhete de papel numa lotérica. '
              'Prêmios grandes são pagos numa agência da Caixa.',
              style: t.textTheme.bodyLarge?.copyWith(
                color: cs.onTertiaryContainer,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (onOuvir != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onOuvir,
              icon: Icon(falando ? Icons.stop : Icons.volume_up),
              label: Text(falando ? 'Parar' : 'Ouvir o resultado'),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Avisar quando sair o resultado" (Android). O Android 13+ pergunta a
/// permissão de notificação na primeira vez que a pessoa liga.
class _InterruptorAviso extends StatefulWidget {
  const _InterruptorAviso();
  @override
  State<_InterruptorAviso> createState() => _InterruptorAvisoState();
}

class _InterruptorAvisoState extends State<_InterruptorAviso> {
  bool? _ligado; // null = ainda lendo

  @override
  void initState() {
    super.initState();
    Avisos.estado().then((e) {
      // Ligado sem permissão (retirada nas Configurações) conta como desligado.
      if (mounted) setState(() => _ligado = e.$1 && e.$2);
    });
  }

  Future<void> _trocar(bool v) async {
    if (!v) {
      await Avisos.desativar();
      if (mounted) setState(() => _ligado = false);
      return;
    }
    final ok = await Avisos.ativar();
    if (!mounted) return;
    setState(() => _ligado = ok);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sem permissão para notificar. Dá para liberar em '
            'Configurações > Apps > Mega Lab > Notificações.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: const Icon(Icons.notifications_active_outlined),
      title: const Text('Avisar quando sair o resultado'),
      subtitle: const Text(
        'O celular confere seus jogos guardados e avisa se ganhou.',
      ),
      value: _ligado ?? false,
      onChanged: _ligado == null ? null : _trocar,
    );
  }
}

/// Próximo sorteio na leitura em voz.
String fraseProximo(Loteria l, Proximo p) {
  final virada = ehVirada(l, p);
  final b = StringBuffer(
    '${virada ? 'Próximo sorteio, Mega da Virada' : 'Próximo sorteio'}: '
    '${dataFalada(p.data)}. '
    'Prêmio estimado: ${reaisFalado(p.estimado)}.',
  );
  if (virada) {
    b.write(' Não acumula.');
  } else if (p.acumulado > 0) {
    b.write(' Acumulado: ${reaisFalado(p.acumulado)}.');
  }
  return b.toString();
}

/// A chance de uma aposta simples em escala humana: adivinhar um dia
/// sorteado entre os próximos N anos (Mega: 1 dia em 137.161 anos).
String fraseChance(Loteria l) =>
    'Chance com uma aposta simples: 1 em ${inteiro(l.combinacoes)}. '
    'É como adivinhar um dia sorteado entre os próximos '
    '${inteiro(l.combinacoes / 365)} anos.';

/// Quadro do próximo sorteio: data, prêmio estimado e quanto já acumulou.
class _ProximoSorteio extends StatelessWidget {
  final Loteria loteria;
  final Proximo p;
  const _ProximoSorteio(this.loteria, this.p);

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // O degradê se afasta da cor do texto (escurece sob texto claro, clareia
    // sob texto escuro): o contraste só melhora ao longo do quadro.
    final escuro = Theme.of(context).brightness == Brightness.dark;
    final inicio = escuro ? cs.primaryContainer : cs.primary;
    final texto = escuro ? cs.onPrimaryContainer : cs.onPrimary;
    final fim = texto.computeLuminance() > 0.4 ? Colors.black : Colors.white;
    final virada = ehVirada(loteria, p);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ehMesa(context) ? 12 : 20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [inicio, Color.lerp(inicio, fim, 0.25)!],
        ),
        boxShadow: [
          BoxShadow(
            color: inicio.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              '${virada ? loteria.especial : 'Próximo sorteio'}'
              ' · concurso ${p.numero}',
              style: tt.titleMedium?.copyWith(color: texto),
              textAlign: TextAlign.center,
            ),
            Text(
              dataComDia(p.data),
              style: tt.bodyLarge?.copyWith(color: texto),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              reaisGrande(p.estimado),
              style: tt.headlineMedium?.copyWith(
                color: texto,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              'prêmio estimado',
              style: tt.bodyMedium?.copyWith(color: texto),
            ),
            if (virada) ...[
              const SizedBox(height: 8),
              Text(
                'Não acumula: se ninguém fizer a sena, o prêmio vai para '
                'quem fez a quina.',
                style: tt.bodyMedium?.copyWith(color: texto),
                textAlign: TextAlign.center,
              ),
            ] else if (p.acumulado > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Acumulado: ${reaisGrande(p.acumulado)}',
                style: tt.bodyLarge?.copyWith(color: texto),
                textAlign: TextAlign.center,
              ),
            ],
            if (p.especial > 0 && !virada)
              Text(
                '${loteria.especial} já tem ${reaisGrande(p.especial)} guardados',
                style: tt.bodyMedium?.copyWith(color: texto),
                textAlign: TextAlign.center,
              ),
            Divider(height: 24, color: texto.withValues(alpha: 0.3)),
            Text(
              fraseChance(loteria),
              style: tt.bodySmall?.copyWith(color: texto),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _CartaoJogo extends StatelessWidget {
  final int n;
  final Loteria l;
  final Conferencia c;
  final Map<int, double> premio;
  final VoidCallback onEditar;
  final VoidCallback onRemover;
  const _CartaoJogo({
    required this.n,
    required this.l,
    required this.c,
    required this.premio,
    required this.onEditar,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // Faixa ganha sem valor publicado (ninguém mais ganhou, ou ainda em apuração).
    final semValor = c.premios.keys.any((f) => (premio[f] ?? 0) == 0);
    if (ehMesa(context)) return _linha(tt, cs);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: c.ganhou ? cs.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Jogo $n', style: tt.titleMedium),
                const Spacer(),
                IconButton(
                  tooltip: 'Corrigir',
                  onPressed: onEditar,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Tirar',
                  onPressed: onRemover,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Bolas(c.jogo, destaque: c.acertadas, tamanho: 40),
            const SizedBox(height: 12),
            Text(
              frase(l, c),
              style: (c.ganhou ? tt.titleLarge : tt.titleMedium)?.copyWith(
                fontWeight: c.ganhou ? FontWeight.bold : null,
              ),
              textAlign: TextAlign.center,
            ),
            if (c.ganhou && c.valor > 0)
              Text(
                'Prêmio aproximado: ${reais(c.valor)}'
                '${semValor ? ' (falta o valor de uma faixa)' : ''}',
                style: tt.bodyLarge,
                textAlign: TextAlign.center,
              )
            else if (c.ganhou)
              Text(
                'O valor ainda não foi divulgado.',
                style: tt.bodyLarge,
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }

  /// Uma linha por jogo, como numa tabela.
  Widget _linha(TextTheme tt, ColorScheme cs) {
    final tinta = c.ganhou ? cs.onTertiaryContainer : cs.onSurface;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: c.ganhou ? cs.tertiaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text('$n', style: tt.titleMedium?.copyWith(color: tinta)),
            ),
            Expanded(
              flex: 3,
              child: Bolas(
                c.jogo,
                destaque: c.acertadas,
                tamanho: 34,
                alinhamento: WrapAlignment.start,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    frase(l, c),
                    style: tt.bodyMedium?.copyWith(
                      color: tinta,
                      fontWeight: c.ganhou ? FontWeight.w700 : null,
                    ),
                  ),
                  if (c.ganhou)
                    Text(
                      c.valor > 0
                          ? 'Prêmio aproximado: ${reais(c.valor)}'
                          : 'O valor ainda não foi divulgado.',
                      style: tt.bodySmall?.copyWith(color: tinta),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Corrigir',
              onPressed: onEditar,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Tirar',
              onPressed: onRemover,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class _Golpes extends StatelessWidget {
  const _Golpes();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    Widget item(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  '),
          Expanded(child: Text(s, style: tt.bodyLarge)),
        ],
      ),
    );
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        leading: const Icon(Icons.shield_outlined),
        title: const Text('Cuidado com golpes'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        children: [
          item(
            'O bilhete é o seu dinheiro: quem estiver com ele recebe o '
            'prêmio. Não mande foto do bilhete para ninguém, nem pelo '
            'WhatsApp.',
          ),
          item(
            'A Caixa não liga, não manda mensagem e nunca pede PIX, '
            'depósito ou taxa para "liberar" prêmio. Quem pede é golpista.',
          ),
          item(
            'Prêmio se recebe com o bilhete de papel, numa lotérica ou '
            'agência da Caixa. Você tem 90 dias depois do sorteio.',
          ),
          item(
            'Desconfie de quem diz ter um bilhete premiado e quer vender '
            'ou "dividir" com você: é o golpe do bilhete premiado.',
          ),
          item(
            'Este app só confere. Ele não é da Caixa e não paga prêmio. '
            'O resultado oficial está em loterias.caixa.gov.br.',
          ),
          FilledButton.tonalIcon(
            onPressed: () => abrir<void>(context, const GolpesTela()),
            icon: const Icon(Icons.phishing),
            label: const Text('Treinar: golpe ou verdade?'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

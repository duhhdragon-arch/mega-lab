import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/bolao.dart';
import '../core/dados.dart';
import '../core/generator.dart';
import '../core/historico.dart';
import '../core/loterias.dart';
import '../core/meus_jogos.dart';
import '../core/patterns.dart';
import '../core/virada.dart';
import 'bolao_tela.dart';
import 'bolas.dart';
import 'estado.dart';
import 'formato.dart';
import 'multidao_tela.dart';
import 'pecas.dart';
import 'volante.dart';

/// Quantos jogos dá para gerar de uma vez.
const maxJogosGerar = 10;

class GerarTab extends StatefulWidget {
  /// Último jogo da Mega gerado, para a aba Simular (que é só da Mega).
  final ValueNotifier<List<int>?> jogoAtual;
  const GerarTab({super.key, required this.jogoAtual});
  @override
  State<GerarTab> createState() => _GerarTabState();
}

class _GerarTabState extends State<GerarTab> {
  Loteria _l = megaSena;
  var _k = megaSena.minMarcadas;
  var _n = 1;
  var _fixos = <int>[]; // números da sorte
  var _filtrar = true;
  List<List<int>> _jogos = const [];
  Map<String, List<List<int>>> _historico = {};
  final _guardados = <String>{}; // jogos já guardados nesta sessão

  @override
  void initState() {
    super.initState();
    _carregar();
    pedidoGerar.addListener(_gerar);
  }

  @override
  void dispose() {
    pedidoGerar.removeListener(_gerar);
    super.dispose();
  }

  Future<void> _carregar() async {
    final prefs = await SharedPreferences.getInstance();
    final h = lerHistorico(prefs.getString(chaveHistorico));
    if (mounted) setState(() => _historico = h);
  }

  void _trocarLoteria(Loteria l) {
    loteriaNoGerar.value = l;
    setState(() {
      _l = l;
      _k = l.minMarcadas;
      _fixos = [];
      _jogos = const [];
    });
  }

  Future<void> _gerar() async {
    final jogos = _n == 1
        ? [gerarJogo(_k, loteria: _l, filtrar: _filtrar, fixos: _fixos).dezenas]
        : gerarJogosBolao(_l, _n, _k, filtrar: _filtrar, fixos: _fixos);
    setState(() {
      _jogos = jogos;
      for (final j in jogos.reversed) {
        _historico = comNovoJogo(_historico, _l, j);
      }
    });
    if (_l == megaSena) widget.jogoAtual.value = jogos.first;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveHistorico, jsonEncode(_historico));
  }

  Future<void> _escolherFixos() async {
    final f = await escolherNumeros(
      context,
      _l,
      titulo: 'Números da sorte',
      maximo: maxFixos,
      inicial: _fixos,
    );
    if (f != null && mounted) setState(() => _fixos = f);
  }

  void _copiar(List<List<int>> jogos) {
    Clipboard.setData(ClipboardData(text: jogos.map(jogoTexto).join('\n')));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          jogos.length == 1 ? 'Jogo copiado' : '${jogos.length} jogos copiados',
        ),
      ),
    );
  }

  String _chave(List<int> d) => '${_l.id}:${d.join(',')}';

  /// Manda os jogos para a aba Conferir: depois do sorteio, é só abrir lá.
  Future<void> _guardar(List<List<int>> jogos) async {
    final l = _l;
    final chaves = jogos.map(_chave).toList();
    final meus = await MeusJogos.carregar();
    final novos = await meus.adicionar(l, jogos);
    meusJogosMudaram.value++;
    if (!mounted) return;
    setState(() => _guardados.addAll(chaves));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          jogos.length > 1
              ? '$novos jogo(s) guardado(s) na aba Conferir (${l.nome}).'
              : novos > 0
              ? 'Guardado na aba Conferir (${l.nome}).'
              : 'Esse jogo já estava na aba Conferir.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mesa = ehMesa(context);
    final hist = _historico[_l.id] ?? const <List<int>>[];
    final virada = [
      if (_l == megaSena)
        ValueListenableBuilder(
          valueListenable: proximoDaMega,
          builder: (_, p, _) => p == null || !ehVirada(megaSena, p)
              ? const SizedBox.shrink()
              : _QuadroVirada(p),
        ),
    ];
    final opcoes = _opcoes(context);
    final recentes = [if (hist.isNotEmpty) _recentes(context, hist)];
    return Pagina(
      titulo: 'Gerar',
      descricao: 'A sorte escolhe, a estatística foge da multidão',
      seletor: EscolhaLoteria(_l, _trocarLoteria),
      ladoEsquerdo: true,
      lado: [opcoes],
      principal: [
        ...virada,
        if (_jogos.isNotEmpty)
          _resultado(context)
        else
          const Vazio(
            icone: Icons.casino_outlined,
            titulo: 'Seus jogos aparecem aqui',
            texto: 'Escolha as opções ao lado e clique em Gerar, ou Ctrl+G.',
          ),
        ...recentes,
      ],
      children: [
        ...virada,
        if (_jogos.isNotEmpty) _resultado(context),
        opcoes,
        // Na janela larga, estas duas ficam no menu lateral.
        if (!mesa) ...[
          if (_l == megaSena)
            Atalho(
              icone: Icons.grid_on,
              titulo: 'O que o povo joga',
              texto: 'Mapa das 60 dezenas, medido com dados da Caixa.',
              onTap: () => abrir<void>(context, const MultidaoTela()),
            ),
          Atalho(
            icone: Icons.groups,
            titulo: 'Bolão',
            texto: 'Jogos, cotas e um código que prova que a lista não mudou.',
            onTap: () => abrir<void>(context, const BolaoTela()),
          ),
        ],
        ...recentes,
      ],
    );
  }

  Widget _opcoes(BuildContext context) => Quadro(
    children: [
      Text(
        'Dezenas: $_k  ·  ${reais(_l.preco(_k))}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Slider(
        value: _k.toDouble(),
        min: _l.minMarcadas.toDouble(),
        max: _l.maxGerar.toDouble(),
        divisions: _l.maxGerar - _l.minMarcadas,
        label: '$_k',
        onChanged: (v) => setState(() => _k = v.round()),
      ),
      Row(
        children: [
          const Expanded(child: Text('Quantidade de jogos')),
          Contador(
            nome: 'jogos',
            valor: _n,
            maximo: maxJogosGerar,
            onMudar: (v) => setState(() => _n = v),
          ),
        ],
      ),
      if (_n > 1) LinhaValor('Total', reais(_l.preco(_k) * _n), forte: true),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Números da sorte'),
        subtitle: Text(
          _fixos.isEmpty
              ? 'Escolha até $maxFixos. O app completa o resto.'
              : 'Entram em todo jogo: ${jogoTexto(_fixos)}',
        ),
        trailing: _fixos.isEmpty
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: 'Tirar os números da sorte',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _fixos = []),
              ),
        onTap: _escolherFixos,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          _l == megaSena ? 'Fugir da multidão' : 'Evitar padrões populares',
        ),
        subtitle: const Text(
          'Não aumenta a chance de ganhar, mas reduz a chance de dividir o prêmio.',
        ),
        value: _filtrar,
        onChanged: (v) => setState(() => _filtrar = v),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _gerar,
        icon: const Icon(Icons.casino),
        label: Text(
          _n == 1
              ? 'Gerar jogo da ${_l.nome}'
              : 'Gerar $_n jogos da ${_l.nome}',
        ),
      ),
    ],
  );

  Widget _recentes(BuildContext context, List<List<int>> hist) => Quadro(
    titulo: 'Últimos jogos da ${_l.nome}',
    icone: Icons.history,
    children: [
      for (final h in hist)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(jogoTexto(h)),
          trailing: _botoes(h),
          onTap: _l == megaSena ? () => widget.jogoAtual.value = h : null,
        ),
    ],
  );

  Widget _botoes(List<int> j) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Guardar para conferir',
        icon: Icon(
          _guardados.contains(_chave(j))
              ? Icons.bookmark_added
              : Icons.bookmark_add_outlined,
          size: 20,
          color: Theme.of(context).colorScheme.primary,
        ),
        onPressed: () => _guardar([j]),
      ),
      IconButton(
        tooltip: 'Copiar',
        icon: const Icon(Icons.copy, size: 18),
        onPressed: () => _copiar([j]),
      ),
    ],
  );

  /// Cada jogo novo entra crescendo, como bola que cai do globo; com vários
  /// jogos, um depois do outro.
  Widget _entrada(int i, List<int> j, Widget bolas) =>
      TweenAnimationBuilder<double>(
        key: ObjectKey(j),
        tween: Tween(begin: 0.8, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: 350 + 60 * i),
        curve: Curves.easeOutBack,
        builder: (_, v, filho) => Transform.scale(scale: v, child: filho),
        child: bolas,
      );

  Widget _resultado(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final mesa = ehMesa(context);
    final um = _jogos.length == 1;
    final analises = [for (final j in _jogos) analisar(j, loteria: _l)];
    final guardados = _jogos.every((j) => _guardados.contains(_chave(j)));
    final fixos = _fixos.toSet();
    return Quadro(
      titulo: um ? null : '${_jogos.length} jogos da ${_l.nome}',
      icone: Icons.casino_outlined,
      children: [
        for (final (i, j) in _jogos.indexed)
          if (mesa && !um) ...[
            if (i > 0) const Divider(height: 16),
            Row(
              children: [
                SizedBox(width: 28, child: Text('${i + 1}')),
                Expanded(
                  child: _entrada(
                    i,
                    j,
                    Bolas(
                      j,
                      destaque: fixos,
                      tamanho: 34,
                      alinhamento: WrapAlignment.start,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 128,
                  child: Tooltip(
                    message: [
                      _popularidade(analises[i]),
                      ...analises[i].padroes.map((p) => p.descricao),
                    ].join('\n'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Popularidade ${analises[i].popularidade}',
                          style: tt.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Medidor(analises[i].popularidade),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _botoes(j),
              ],
            ),
          ] else ...[
            if (i > 0) const Divider(height: 28),
            if (mesa) const SizedBox(height: 12),
            _entrada(
              i,
              j,
              Bolas(
                j,
                destaque: fixos,
                tamanho: !um
                    ? 36
                    : j.length > 10
                    ? 38
                    : mesa
                    ? 56
                    : 44,
              ),
            ),
            SizedBox(height: um ? 16 : 8),
            Text(
              _popularidade(analises[i]),
              style: um ? tt.titleSmall : tt.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Center(
              child: SizedBox(
                width: 240,
                child: Medidor(analises[i].popularidade),
              ),
            ),
            if (analises[i].padroes.isNotEmpty)
              Text(
                'Padrões: ${analises[i].padroes.map((p) => p.descricao).join('; ')}',
                textAlign: TextAlign.center,
              ),
          ],
        const SizedBox(height: 10),
        Text(
          'Chance do prêmio principal: '
          '1 em ${inteiro(_l.umEmPrincipal(_jogos.first.length) / _jogos.length)}',
          textAlign: TextAlign.center,
          style: tt.bodySmall,
        ),
        if (_l == megaSena && analises.every((a) => a.limpo))
          ValueListenableBuilder(
            valueListenable: proximoDaMega,
            builder: (_, p, _) => p == null || !ehVirada(megaSena, p)
                ? const SizedBox.shrink()
                : _SeSair(p, [for (final a in analises) a.vezes!]),
          ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: guardados ? null : () => _guardar(_jogos),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: Text(
                um ? 'Guardar para conferir' : 'Guardar os ${_jogos.length}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _copiar(_jogos),
              icon: const Icon(Icons.copy),
              label: Text(um ? 'Copiar' : 'Copiar todos'),
            ),
          ],
        ),
      ],
    );
  }

  String _popularidade(Analise a) {
    final base = 'Popularidade: ${a.popularidade}/100';
    if (a.vezes == null || !a.limpo) return base;
    return a.popularidade <= 50
        ? '$base · menos jogado que ${100 - a.popularidade}% dos jogos'
        : '$base · mais jogado que ${a.popularidade}% dos jogos';
  }
}

/// Prêmio, prazo e hora do sorteio da Virada.
class _QuadroVirada extends StatelessWidget {
  final Proximo p;
  const _QuadroVirada(this.p);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final tt = t.textTheme.apply(
      bodyColor: cs.onTertiaryContainer,
      displayColor: cs.onTertiaryContainer,
    );
    final mesa = ehMesa(context);
    final prazo = prazoVirada(p), sorteio = sorteioVirada(p);
    final falta = prazo == null ? null : contagem(prazo, DateTime.now());
    final premio = Column(
      crossAxisAlignment: mesa
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text('Mega da Virada · concurso ${p.numero}', style: tt.titleSmall),
        Text(
          reaisGrande(p.estimado),
          style: tt.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
    final prazos = Column(
      crossAxisAlignment: mesa
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.center,
      children: [
        if (prazo != null)
          Text(
            falta ?? 'Apostas encerradas. Boa sorte!',
            style: tt.titleMedium,
            textAlign: TextAlign.center,
          ),
        if (falta != null)
          Text(
            'Até ${dataComDia(prazo!)}, ${prazo.hour}h',
            style: tt.bodyMedium,
          ),
        Text(
          'Sorteio: ${dataComDia(p.data)}'
          '${sorteio == null ? '' : ', ${sorteio.hour}h'}',
          style: tt.bodyMedium,
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(mesa ? 12 : 20),
      ),
      child: mesa
          ? Row(
              children: [
                Expanded(child: premio),
                const SizedBox(width: 16),
                prazos,
              ],
            )
          : Column(children: [premio, const SizedBox(height: 8), prazos]),
    );
  }
}

/// Com quantos dividir se um dos jogos sair na Virada, comparado a um jogo de
/// datas.
class _SeSair extends StatelessWidget {
  final Proximo p;
  final List<double> vezes;
  const _SeSair(this.p, this.vezes);

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final media = vezes.reduce((a, b) => a + b) / vezes.length;
    final meu = Divisao(media), datas = Divisao(vezesDatas);
    // Espaço que não quebra dentro de cada metade: no celular a linha parte
    // no meio, e não entre "R$" e o número.
    String linha(Divisao d) {
      final n = d.outros.round();
      return [
        '$n ${n == 1 ? 'pessoa' : 'pessoas'}',
        reaisGrande(p.estimado * d.parte),
      ].map((x) => x.replaceAll(' ', '\u00A0')).join(' · ');
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          Text(
            vezes.length == 1
                ? 'Se ele sair na Virada, divide com umas'
                : 'Se um deles sair na Virada, divide com umas',
            style: tt.titleSmall,
          ),
          LinhaValor(
            vezes.length == 1 ? 'Este jogo' : 'Estes jogos',
            linha(meu),
            forte: true,
          ),
          LinhaValor('Um jogo só de datas', linha(datas)),
          Text(
            'Estimativa com as apostas da última Virada, de margem larga. Só vale se o '
            'jogo sair, e a chance disso é igual para todos.',
            style: tt.bodySmall,
          ),
        ],
      ),
    );
  }
}

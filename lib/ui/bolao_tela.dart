import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/bolao.dart';
import '../core/loterias.dart';
import '../core/meus_jogos.dart';
import 'bolas.dart';
import 'estado.dart';
import 'formato.dart';
import 'pecas.dart';

String _centavos(int c) => reais(c / 100);

void _aviso(BuildContext context, String s) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(s)));

/// Porta de entrada: bolões guardados, criar um novo, conferir um recebido.
class BolaoTela extends StatefulWidget {
  final LoteriasApi? api; // para os testes
  const BolaoTela({super.key, this.api});
  @override
  State<BolaoTela> createState() => _BolaoTelaState();
}

class _BolaoTelaState extends State<BolaoTela> {
  late final _api = widget.api ?? LoteriasApi();
  Boloes? _boloes;

  @override
  void initState() {
    super.initState();
    Boloes.carregar().then((b) {
      if (mounted) setState(() => _boloes = b);
    });
  }

  Future<void> _novo() async {
    final b = await abrir<Bolao>(context, _NovoBolao(_api));
    if (b == null) return;
    await _boloes!.adicionar(b);
    if (!mounted) return;
    setState(() {});
    await _ver(b);
  }

  Future<void> _ver(Bolao b) async {
    final apagar = await abrir<bool>(context, _DetalheBolao(b, _api));
    if (apagar != true) return;
    await _boloes!.remover(b);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lista = _boloes?.lista ?? const <Bolao>[];
    const explica = Quadro(
      titulo: 'Bolão com lista travada',
      icone: Icons.lock_outline,
      children: [
        Text(
          'O app sorteia os jogos, divide as cotas e gera um código da '
          'lista. Mande o código no grupo antes do sorteio: depois, qualquer '
          'pessoa confere que nenhum jogo ou nome foi trocado.',
        ),
      ],
    );
    final botoes = [
      FilledButton.icon(
        onPressed: _boloes == null ? null : _novo,
        icon: const Icon(Icons.group_add),
        label: const Text('Criar bolão'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => abrir<void>(context, const _ConferirRecebido()),
        icon: const Icon(Icons.verified_outlined),
        label: const Text('Conferir um que recebi'),
      ),
      const SizedBox(height: 24),
    ];
    final guardados = [
      for (final b in lista)
        Atalho(
          icone: Icons.groups,
          titulo: '${b.loteria.nome} · ${b.concurso}',
          texto:
              '${b.jogos.length} jogo(s), ${b.participantes.length} pessoa(s), '
              '${_centavos(b.custoCentavos)}',
          onTap: () => _ver(b),
        ),
    ];
    return TelaExtra(
      titulo: 'Bolão',
      descricao: 'Jogos em grupo, com prova de que a lista não mudou',
      lado: (_) => [...botoes, explica],
      principal: (_) => guardados.isNotEmpty
          ? guardados
          : const [
              Vazio(
                icone: Icons.groups_outlined,
                titulo: 'Nenhum bolão ainda',
                texto:
                    'Crie um ao lado: os jogos saem espalhados e sem multidão.',
              ),
            ],
      filhos: (_) => [explica, ...botoes, ...guardados],
    );
  }
}

class _NovoBolao extends StatefulWidget {
  final LoteriasApi api;
  const _NovoBolao(this.api);
  @override
  State<_NovoBolao> createState() => _NovoBolaoState();
}

class _NovoBolaoState extends State<_NovoBolao> {
  final _concurso = TextEditingController();
  final _nome = TextEditingController();
  final _focoNome = FocusNode();
  Loteria _l = megaSena;
  int? _proximo; // primeiro concurso ainda não sorteado, se a Caixa respondeu
  var _k = megaSena.minMarcadas;
  var _n = 5;
  final _pessoas = <Participante>[];
  String? _erroNome;

  @override
  void initState() {
    super.initState();
    _buscarProximo();
  }

  @override
  void dispose() {
    _concurso.dispose();
    _nome.dispose();
    _focoNome.dispose();
    super.dispose();
  }

  Future<void> _buscarProximo() async {
    final l = _l;
    try {
      final r = await widget.api.resultado(l);
      if (!mounted || l != _l) return;
      setState(() {
        _proximo = r.numero + 1;
        if (_concurso.text.isEmpty) _concurso.text = '$_proximo';
      });
    } catch (_) {
      // sem internet: a pessoa digita o número
    }
  }

  void _trocar(Loteria l) {
    setState(() {
      _l = l;
      _k = l.minMarcadas;
      _proximo = null;
      _concurso.clear();
    });
    _buscarProximo();
  }

  void _adicionar() {
    final n = limparNome(_nome.text);
    setState(() {
      if (n == null) {
        _erroNome = 'Digite um nome de até $maxNome letras.';
      } else if (_pessoas.any((p) => p.nome.toLowerCase() == n.toLowerCase())) {
        _erroNome = 'Esse nome já está na lista.';
      } else if (_pessoas.length >= maxParticipantes) {
        _erroNome = 'O limite é de $maxParticipantes pessoas.';
      } else {
        _erroNome = null;
        _pessoas.add(Participante(n, 1));
        _nome.clear();
      }
    });
    _focoNome.requestFocus();
  }

  Future<void> _fechar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.lock_outline),
        title: const Text('Fechar o bolão?'),
        content: Text(
          'O app vai sortear $_n jogo(s) e travar a lista. '
          'Para mudar alguém depois, só criando outro bolão.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Fechar bolão'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final n = int.tryParse(_concurso.text.trim()) ?? 0;
      if (_proximo != null && n > 0 && n < _proximo!) {
        throw FormatException(
          'O concurso $n já foi sorteado. O próximo é o $_proximo.',
        );
      }
      final b = Bolao(
        loteria: _l,
        concurso: n,
        jogos: gerarJogosBolao(_l, _n, _k),
        participantes: [..._pessoas],
      );
      Navigator.pop(context, b);
    } on FormatException catch (e) {
      _aviso(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cotas = _pessoas.fold(0, (s, p) => s + p.cotas);
    final custo = (_l.preco(_k) * 100).round() * _n;
    final jogos = Quadro(
      titulo: 'Jogos',
      icone: Icons.casino_outlined,
      children: [
        TextField(
          controller: _concurso,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(labelText: 'Número do concurso'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(child: Text('Quantidade de jogos')),
            Contador(
              nome: 'jogos',
              valor: _n,
              maximo: maxJogosBolao,
              onMudar: (v) => setState(() => _n = v),
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: Text('Dezenas em cada jogo')),
            Contador(
              nome: 'dezenas',
              valor: _k,
              minimo: _l.minMarcadas,
              maximo: _l.maxGerar,
              onMudar: (v) => setState(() => _k = v),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Os jogos saem espalhados, repetindo poucas dezenas entre si. '
          'A chance do prêmio principal não muda: só evita que todos '
          'ganhem ou percam juntos.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
    final pessoas = Quadro(
      titulo: 'Participantes',
      icone: Icons.groups_outlined,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _nome,
                focusNode: _focoNome,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _adicionar(),
                decoration: InputDecoration(
                  labelText: 'Nome ou apelido',
                  errorText: _erroNome,
                  errorMaxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Adicionar pessoa',
              iconSize: 28,
              padding: const EdgeInsets.all(14),
              onPressed: _adicionar,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        for (var i = 0; i < _pessoas.length; i++)
          Row(
            children: [
              Expanded(child: Text(_pessoas[i].nome)),
              Contador(
                nome: 'cotas de ${_pessoas[i].nome}',
                valor: _pessoas[i].cotas,
                maximo: maxCotasPorPessoa,
                onMudar: (v) => setState(
                  () => _pessoas[i] = Participante(_pessoas[i].nome, v),
                ),
              ),
              IconButton(
                tooltip: 'Tirar ${_pessoas[i].nome}',
                onPressed: () => setState(() => _pessoas.removeAt(i)),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
      ],
    );
    final fechar = [
      Quadro(
        children: [
          LinhaValor('Total da aposta', _centavos(custo), forte: true),
          LinhaValor('Cotas', '$cotas'),
          if (cotas > 0)
            LinhaValor(
              'Valor de cada cota',
              _centavos((custo + cotas - 1) ~/ cotas),
            ),
        ],
      ),
      FilledButton.icon(
        onPressed: _pessoas.isEmpty ? null : _fechar,
        icon: const Icon(Icons.lock_outline),
        label: const Text('Sortear jogos e fechar'),
      ),
    ];
    final loteria = [EscolhaLoteria(_l, _trocar), const SizedBox(height: 16)];
    return TelaExtra(
      titulo: 'Novo bolão',
      loteria: _l,
      lado: (_) => [...loteria, jogos, ...fechar],
      principal: (_) => [pessoas],
      filhos: (_) => [...loteria, jogos, pessoas, ...fechar],
    );
  }
}

/// Jogos e participantes, com acertos e valores se já houver [resultado].
class _ListaBolao extends StatelessWidget {
  final Bolao b;
  final Resultado? resultado;
  const _ListaBolao(this.b, {this.resultado});

  @override
  Widget build(BuildContext context) {
    final r = resultado;
    final rateio = r == null ? null : ratear(b, r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Quadro(
          titulo: 'Participantes',
          icone: Icons.groups_outlined,
          children: [
            for (final (i, p) in b.participantes.indexed)
              LinhaValor(
                p.nome,
                rateio == null
                    ? '${p.cotas} cota(s) · '
                          '${_centavos(b.cotaCentavos * p.cotas)}'
                    : 'recebe ${_centavos(rateio.partes[i])}',
              ),
            if (rateio != null && rateio.sobra > 0)
              LinhaValor(
                'Sobra que não divide por igual',
                _centavos(rateio.sobra),
              ),
          ],
        ),
        Quadro(
          titulo: '${b.jogos.length} jogo(s)',
          icone: Icons.casino_outlined,
          children: [
            for (final j in b.jogos)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Bolas(
                      j,
                      tamanho: 34,
                      destaque: {if (r != null) ...j.where(r.dezenas.contains)},
                    ),
                    if (r != null) ...[
                      const SizedBox(height: 6),
                      Text(frase(b.loteria, conferir(r, j))),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DetalheBolao extends StatefulWidget {
  final Bolao b;
  final LoteriasApi api;
  const _DetalheBolao(this.b, this.api);
  @override
  State<_DetalheBolao> createState() => _DetalheBolaoState();
}

class _DetalheBolaoState extends State<_DetalheBolao> {
  Resultado? _r;
  bool _buscando = false;

  Future<void> _copiar(String texto, String aviso) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) _aviso(context, aviso);
  }

  Future<void> _resultado() async {
    setState(() => _buscando = true);
    try {
      final r = await widget.api.resultado(widget.b.loteria, widget.b.concurso);
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) _aviso(context, '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _guardar() async {
    final meus = await MeusJogos.carregar();
    final n = await meus.adicionar(widget.b.loteria, widget.b.jogos);
    meusJogosMudaram.value++;
    if (mounted) _aviso(context, '$n jogo(s) guardado(s) na aba Conferir.');
  }

  Future<void> _apagar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar este bolão?'),
        content: const Text(
          'O segredo vai junto. Se você já mandou o código no grupo e ainda '
          'não mandou a lista, ninguém mais vai conseguir conferir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final r = _r;
    final total = r == null ? 0 : ratear(b, r).total;
    final ganhou = r != null && b.jogos.any((j) => conferir(r, j).ganhou);
    return TelaExtra(
      titulo: '${b.loteria.nome} · ${b.concurso}',
      loteria: b.loteria,
      filhos: (context) => [
        Quadro(
          titulo: '1. Antes do sorteio: mande o código',
          icone: Icons.lock_outline,
          children: [
            SelectableText(
              b.codigo,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _copiar(
                b.mensagemCodigo,
                'Copiado. Cole no grupo antes do sorteio.',
              ),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar código'),
            ),
            const SizedBox(height: 8),
            Text(
              'Só vale se chegar no grupo antes do sorteio: a hora da mensagem '
              'é a prova.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        Quadro(
          titulo: '2. Depois: mande a lista',
          icone: Icons.lock_open,
          children: [
            const Text(
              'Com a lista, cada pessoa confere o código no próprio app. Se '
              'preferir mostrar os jogos antes do sorteio, pode: o código '
              'continua valendo.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _copiar(b.mensagemLista, 'Lista copiada.'),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar lista'),
            ),
          ],
        ),
        if (r != null)
          Resposta(
            boa: true,
            titulo: !ganhou
                ? 'Nenhum jogo premiado'
                : total == 0
                ? 'Bolão premiado! Valor ainda não divulgado'
                : 'O bolão ganhou ${_centavos(total)}',
            texto: 'Sorteio de ${r.data}: ${jogoTexto(r.dezenas)}',
          )
        else ...[
          FilledButton.tonalIcon(
            onPressed: _buscando ? null : _resultado,
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(_buscando ? 'Buscando…' : 'Conferir resultado'),
          ),
          const SizedBox(height: 16),
        ],
        _ListaBolao(b, resultado: r),
        OutlinedButton.icon(
          onPressed: _guardar,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Guardar jogos na aba Conferir'),
        ),
        TextButton.icon(
          onPressed: _apagar,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Apagar bolão'),
        ),
      ],
    );
  }
}

/// Lado do participante: código antigo + lista nova → bate ou não bate.
class _ConferirRecebido extends StatefulWidget {
  const _ConferirRecebido();
  @override
  State<_ConferirRecebido> createState() => _ConferirRecebidoState();
}

class _ConferirRecebidoState extends State<_ConferirRecebido> {
  final _codigo = TextEditingController();
  final _lista = TextEditingController();
  Bolao? _lido;
  bool _bate = false;
  String? _erro;

  @override
  void dispose() {
    _codigo.dispose();
    _lista.dispose();
    super.dispose();
  }

  /// Texto mudou: o veredito antigo não vale mais.
  void _limpar() => setState(() {
    _lido = null;
    _erro = null;
  });

  void _conferir() {
    FocusScope.of(context).unfocus();
    _limpar();
    setState(() {
      try {
        final codigo = lerCodigo(_codigo.text);
        final b = lerLista(_lista.text);
        _bate = b.codigo == codigo;
        _lido = b;
      } on FormatException catch (e) {
        _erro = e.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _lido;
    return TelaExtra(
      titulo: 'Conferir bolão',
      loteria: b?.loteria ?? megaSena,
      filhos: (context) => [
        Quadro(
          children: [
            TextField(
              controller: _codigo,
              onChanged: (_) => _limpar(),
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Mensagem com o código',
                helperText: 'A que chegou antes do sorteio',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _lista,
              onChanged: (_) => _limpar(),
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Mensagem com a lista',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _conferir,
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Conferir'),
            ),
          ],
        ),
        if (_erro != null)
          Resposta(boa: false, titulo: 'Não deu para ler', texto: _erro!),
        if (b != null) ...[
          Resposta(
            boa: _bate,
            titulo: _bate ? 'A lista é a mesma' : 'A lista NÃO bate',
            texto: _bate
                ? 'Nada mudou desde que o código foi enviado. Confira abaixo '
                      'se o seu nome e as suas cotas estão certos, e veja no '
                      'grupo se o código chegou antes do sorteio.'
                : 'Algum jogo, nome ou cota mudou depois do código, ou as '
                      'mensagens são de bolões diferentes. Peça explicação ao '
                      'organizador.',
          ),
          _ListaBolao(b),
        ],
        const Quadro(
          titulo: 'O que isto não prova',
          icone: Icons.info_outline,
          children: [
            Text(
              'O código prova que a lista não mudou, não que a aposta foi '
              'paga. Para isso, o mais seguro é o Bolão Caixa, feito na '
              'lotérica: cada pessoa recebe o recibo da própria cota.',
            ),
          ],
        ),
      ],
    );
  }
}

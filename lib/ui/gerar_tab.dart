import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dados.dart';
import '../core/generator.dart';
import '../core/historico.dart';
import '../core/loterias.dart';
import '../core/meus_jogos.dart';
import 'bolao_tela.dart';
import 'bolas.dart';
import 'estado.dart';
import 'formato.dart';
import 'pecas.dart';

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
  var _filtrar = true;
  var _maisAltas = false;
  JogoGerado? _jogo;
  Map<String, List<List<int>>> _historico = {};
  final _guardados = <String>{}; // jogos já guardados nesta sessão

  @override
  void initState() {
    super.initState();
    _carregar();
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
      _jogo = null;
    });
  }

  Future<void> _gerar() async {
    final j = gerarJogo(
      _k,
      loteria: _l,
      filtrar: _filtrar,
      maisAltas: _maisAltas,
    );
    setState(() {
      _jogo = j;
      _historico = comNovoJogo(_historico, _l, j.dezenas);
    });
    if (_l == megaSena) widget.jogoAtual.value = j.dezenas;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(chaveHistorico, jsonEncode(_historico));
  }

  void _copiar(List<int> d) {
    Clipboard.setData(ClipboardData(text: jogoTexto(d)));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Jogo copiado')));
  }

  /// Manda o jogo para a aba Conferir: depois do sorteio, é só abrir lá.
  Future<void> _guardar(Loteria l, List<int> d) async {
    final meus = await MeusJogos.carregar();
    final novos = await meus.adicionar(l, [d]);
    meusJogosMudaram.value++;
    if (!mounted) return;
    setState(() => _guardados.add('${l.id}:${d.join(',')}'));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          novos > 0
              ? 'Guardado na aba Conferir (${l.nome}).'
              : 'Esse jogo já estava na aba Conferir.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final j = _jogo;
    final hist = _historico[_l.id] ?? const <List<int>>[];
    final passos = _l.maxGerar - _l.minMarcadas;
    return Pagina(
      children: [
        EscolhaLoteria(_l, _trocarLoteria),
        if (j != null)
          Quadro(
            children: [
              // Cada jogo novo entra crescendo, como bola que cai do globo.
              TweenAnimationBuilder<double>(
                key: ObjectKey(j),
                tween: Tween(begin: 0.8, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                builder: (_, v, filho) =>
                    Transform.scale(scale: v, child: filho),
                child: Bolas(
                  j.dezenas,
                  tamanho: j.dezenas.length > 10 ? 38 : 44,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Popularidade: ${j.analise.popularidade}/100',
                style: tt.titleSmall,
                textAlign: TextAlign.center,
              ),
              Text(
                j.analise.limpo
                    ? 'Nenhum padrão popular encontrado.'
                    : 'Padrões: ${j.analise.padroes.map((p) => p.descricao).join('; ')}',
                textAlign: TextAlign.center,
              ),
              if (_maisAltas && temDezenasAltas(j.loteria))
                Text(
                  '${contarAltas(j.dezenas)} de ${j.dezenas.length} dezenas '
                  'acima de 31.',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall,
                ),
              if (_filtrar && j.tentativas > 1)
                Text(
                  '${j.tentativas - 1} jogo(s) descartado(s) pelo filtro.',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall,
                ),
              const SizedBox(height: 4),
              Text(
                'Chance do prêmio principal: '
                '1 em ${inteiro(j.loteria.umEmPrincipal(j.dezenas.length))}',
                textAlign: TextAlign.center,
                style: tt.bodySmall,
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed:
                        _guardados.contains(
                          '${j.loteria.id}:${j.dezenas.join(',')}',
                        )
                        ? null
                        : () => _guardar(j.loteria, j.dezenas),
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: const Text('Guardar para conferir'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _copiar(j.dezenas),
                    icon: const Icon(Icons.copy),
                    label: const Text('Copiar'),
                  ),
                ],
              ),
            ],
          ),
        Quadro(
          children: [
            Text(
              'Dezenas: $_k  ·  ${reais(_l.preco(_k))}',
              style: tt.titleMedium,
            ),
            Slider(
              value: _k.toDouble(),
              min: _l.minMarcadas.toDouble(),
              max: _l.maxGerar.toDouble(),
              divisions: passos,
              label: '$_k',
              onChanged: (v) => setState(() => _k = v.round()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Evitar padrões populares'),
              subtitle: const Text(
                'Não aumenta a chance de ganhar, mas reduz a chance de dividir o prêmio.',
              ),
              value: _filtrar,
              onChanged: (v) => setState(() => _filtrar = v),
            ),
            // Lotofácil vai de 1 a 25: não há dezenas acima de 31.
            if (temDezenasAltas(_l))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mais números acima de 31'),
                subtitle: Text(
                  'Muita gente joga datas, que vão até 31. Com mais da metade '
                  'das dezenas entre 32 e ${_l.maior}, a chance de ganhar não '
                  'muda, só a chance de dividir o prêmio com muita gente.',
                ),
                value: _maisAltas,
                onChanged: (v) => setState(() => _maisAltas = v),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _gerar,
              icon: const Icon(Icons.casino),
              label: Text('Gerar jogo da ${_l.nome}'),
            ),
          ],
        ),
        Atalho(
          icone: Icons.groups,
          titulo: 'Bolão',
          texto: 'Jogos, cotas e um código que prova que a lista não mudou.',
          onTap: () => abrir<void>(context, const BolaoTela()),
        ),
        if (hist.isNotEmpty)
          Quadro(
            titulo: 'Últimos jogos da ${_l.nome}',
            icone: Icons.history,
            children: [
              for (final h in hist)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(jogoTexto(h)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Guardar para conferir',
                        icon: Icon(
                          Icons.bookmark_add_outlined,
                          size: 20,
                          color: cs.primary,
                        ),
                        onPressed: () => _guardar(_l, h),
                      ),
                      IconButton(
                        tooltip: 'Copiar',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () => _copiar(h),
                      ),
                    ],
                  ),
                  onTap: _l == megaSena
                      ? () => widget.jogoAtual.value = h
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}

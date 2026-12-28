import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../core/leitor_bilhete.dart';
import '../core/loterias.dart';
import 'bolas.dart';
import 'pecas.dart';
import 'volante.dart';

/// O leitor de texto (ML Kit) só existe no Android e no iPhone.
bool get temCamera => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// Resultado confirmado pela pessoa.
class BilheteConfirmado {
  final Loteria loteria;
  final int? concurso;
  final List<List<int>> jogos;
  const BilheteConfirmado(this.loteria, this.concurso, this.jogos);
}

/// Foto do comprovante → texto (no próprio celular) → jogos → a pessoa
/// confere na tela. A foto é apagada logo depois da leitura.
Future<BilheteConfirmado?> lerBilheteComCamera(
  BuildContext context,
  Loteria padrao,
) async {
  final origem = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: const Text('Tirar foto do bilhete'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Escolher uma foto já tirada'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (origem == null) return null;

  final foto = await ImagePicker().pickImage(source: origem, maxWidth: 2400);
  if (foto == null) return null;

  String texto;
  final leitor = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    texto = (await leitor.processImage(InputImage.fromFilePath(foto.path)))
        .text;
  } finally {
    await leitor.close();
    // Comprovante vale dinheiro: não deixa cópia da foto na pasta do app.
    // (Foto escolhida da galeria continua na galeria; só a cópia some.)
    try {
      await File(foto.path).delete();
    } catch (_) {}
  }

  final lido = lerBilhete(texto, padrao: padrao);
  if (!context.mounted) return null;
  return navegador(context).push<BilheteConfirmado>(
    MaterialPageRoute(builder: (_) => _Confirmar(lido, padrao)),
  );
}

class _Confirmar extends StatefulWidget {
  final BilheteLido lido;
  final Loteria padrao;
  const _Confirmar(this.lido, this.padrao);
  @override
  State<_Confirmar> createState() => _ConfirmarState();
}

class _ConfirmarState extends State<_Confirmar> {
  late Loteria _l = widget.lido.loteria ?? widget.padrao;
  late final List<List<int>> _jogos = [...widget.lido.jogos];
  late final _concurso = TextEditingController(
    text: widget.lido.concurso?.toString() ?? '',
  );

  @override
  void dispose() {
    _concurso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final lido = widget.lido;
    return Scaffold(
      appBar: AppBar(title: const Text('Confira o que eu li')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _jogos.isEmpty
                  ? 'Não consegui ler nenhum jogo. Tente outra foto, com o '
                        'bilhete esticado e bem iluminado, ou marque o jogo à mão.'
                  : 'Confira se os números batem com o bilhete. '
                        'Toque num jogo para corrigir.',
              style: tt.titleMedium,
            ),
            if (lido.concursoFinal != null) ...[
              const SizedBox(height: 8),
              Text(
                'Parece teimosinha: concursos ${lido.concurso} a '
                '${lido.concursoFinal}. Confira um de cada vez com as setas.',
                style: tt.bodyLarge,
              ),
            ],
            const SizedBox(height: 16),
            SegmentedButton<Loteria>(
              segments: [
                for (final l in loterias)
                  ButtonSegment(value: l, label: Text(l.nome)),
              ],
              selected: {_l},
              onSelectionChanged: (s) => setState(() {
                _l = s.first;
                _jogos.removeWhere((j) => validarJogo(_l, j) == null);
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _concurso,
              keyboardType: TextInputType.number,
              style: tt.titleLarge,
              decoration: const InputDecoration(
                labelText: 'Concurso (deixe vazio para o último)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < _jogos.length; i++)
              Card(
                child: InkWell(
                  onTap: () async {
                    final j = await abrirVolante(
                      context,
                      _l,
                      inicial: _jogos[i],
                    );
                    if (j != null) setState(() => _jogos[i] = j);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Text('${i + 1}', style: tt.titleLarge),
                        const SizedBox(width: 12),
                        Expanded(child: Bolas(_jogos[i], tamanho: 38)),
                        IconButton(
                          tooltip: 'Tirar este jogo',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _jogos.removeAt(i)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final j = await abrirVolante(context, _l);
                if (j != null) setState(() => _jogos.add(j));
              },
              icon: const Icon(Icons.add),
              label: const Text('Adicionar jogo à mão'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _jogos.isEmpty
                  ? null
                  : () => Navigator.pop(
                      context,
                      BilheteConfirmado(
                        _l,
                        int.tryParse(_concurso.text.trim()),
                        _jogos,
                      ),
                    ),
              child: const Text('Está certo, conferir'),
            ),
          ],
        ),
      ),
    );
  }
}

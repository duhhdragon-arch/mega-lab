/// Interpreta o texto lido de um comprovante de aposta (OCR).
///
/// O OCR erra e o formato do comprovante muda, então isto é só um rascunho:
/// a tela sempre mostra o resultado para a pessoa conferir e corrigir.
library;

import 'loterias.dart';

class BilheteLido {
  final Loteria? loteria;
  final int? concurso; // primeiro concurso (teimosinha: o do começo)
  final int? concursoFinal; // teimosinha: o último
  final List<List<int>> jogos;
  const BilheteLido(
    this.loteria,
    this.concurso,
    this.concursoFinal,
    this.jogos,
  );
}

final _numero = RegExp(r'(?<![\d,.])\d{1,2}(?![\d,.:/])');
final _rotuloJogo = RegExp(r'^(?:APOSTA|JOGO)\s+(?=[A-J]\s*[).:-]?\s+\d)');
final _inicioJogo = RegExp(r'^\s*[A-J]\s*[).:-]?\s+\d');
final _concurso = RegExp(
  r'CONC(?:URSO)?S?\D{0,6}(\d{3,5})(?:\D{1,6}(\d{3,5}))?',
);

/// Uma linha "de números": quase só dezenas, talvez com a letra do jogo
/// (A, B, C…) na frente. Linhas com R$, data, hora ou palavras longas não são.
bool _linhaDeNumeros(String s) {
  if (RegExp(r'R\$|\d{2}/\d{2}|\d:\d{2}|[A-Za-zÀ-ú]{3,}').hasMatch(s)) {
    return false;
  }
  return _numero.allMatches(s).length >= 2;
}

BilheteLido lerBilhete(String texto, {Loteria? padrao}) {
  final linhas = texto
      .toUpperCase()
      .split(RegExp(r'\r?\n'))
      // O OCR às vezes lê o zero como letra O: só troca colado num dígito.
      .map((s) => s.replaceAll(RegExp(r'(?<=\d)O|O(?=\d)'), '0').trim())
      // Comprovante digital (app/site da Caixa): "Aposta A: 6-24-31-...".
      // Sem a palavra, sobra "A: 6-24-..." e a letra abre o jogo como sempre.
      .map((s) => s.replaceFirst(_rotuloJogo, ''))
      .toList();
  final tudo = linhas.join('\n');

  Loteria? loteria;
  for (final l in loterias) {
    if (l.palavras.any(tudo.contains)) {
      loteria = l;
      break;
    }
  }
  loteria ??= padrao;

  int? concurso, concursoFinal;
  final mc = _concurso.firstMatch(tudo);
  if (mc != null) {
    concurso = int.parse(mc.group(1)!);
    if (mc.group(2) != null) {
      final fim = int.parse(mc.group(2)!);
      if (fim > concurso && fim - concurso <= 30) concursoFinal = fim;
    }
  }

  // Junta linhas seguidas de números num jogo (jogo longo quebra em várias
  // linhas). Fecha o jogo: uma letra nova (B, C…), uma linha que não é de
  // números ou, em comprovante sem letras, um jogo que já está completo.
  final minimo = loteria?.minMarcadas ?? 5;
  final jogos = <List<int>>[];
  var atual = <int>[];
  var comLetra = false;
  void fecha() {
    if (atual.isNotEmpty) jogos.add(atual);
    atual = <int>[];
    comLetra = false;
  }

  for (final s in linhas) {
    if (!_linhaDeNumeros(s)) {
      fecha();
      continue;
    }
    final letra = _inicioJogo.hasMatch(s);
    if (letra || (!comLetra && atual.length >= minimo)) fecha();
    comLetra = comLetra || letra;
    atual.addAll(_numero.allMatches(s).map((m) => int.parse(m.group(0)!)));
  }
  fecha();

  final validos = <List<int>>[];
  for (final j in jogos) {
    final v = loteria == null ? null : validarJogo(loteria, j);
    if (v != null && !validos.any((x) => _iguais(x, v))) validos.add(v);
  }
  return BilheteLido(loteria, concurso, concursoFinal, validos);
}

bool _iguais(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

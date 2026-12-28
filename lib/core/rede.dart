/// Leitura da API da Caixa com tempo e tamanho limitados.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A resposta real tem ~10 KB. Mesmo limite do ResultadoWorker.kt.
const maxResposta = 512 * 1024;

/// GET que devolve o status e, se for 200, o JSON. Lê aos pedaços e desiste
/// ao passar de [maxResposta]: com `http.get`, o corpo inteiro iria para a
/// memória antes de dar para medir (CWE-770).
Future<(int, Map<String, dynamic>?)> pedirJson(http.Client c, String url) {
  Future<(int, Map<String, dynamic>?)> pedir() async {
    final r = await c.send(
      http.Request('GET', Uri.parse(url))
        ..headers['Accept'] = 'application/json',
    );
    if (r.statusCode != 200) {
      await r.stream.listen(null).cancel(); // fecha sem ler o corpo
      return (r.statusCode, null);
    }
    final corpo = BytesBuilder(copy: false);
    await for (final parte in r.stream) {
      if (corpo.length + parte.length > maxResposta) {
        throw const FormatException('Resposta grande demais');
      }
      corpo.add(parte);
    }
    return (
      200,
      jsonDecode(utf8.decode(corpo.takeBytes())) as Map<String, dynamic>,
    );
  }

  return pedir().timeout(const Duration(seconds: 15));
}

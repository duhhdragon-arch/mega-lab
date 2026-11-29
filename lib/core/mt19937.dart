/// Mersenne Twister (MT19937), o gerador por trás do `random` do Python.
///
/// Serve para a aba Segurança: mostra que um gerador comum é PREVISÍVEL.
/// Quem observa 624 saídas de 32 bits reconstrói o estado inteiro e prevê
/// todas as próximas, sem saber a semente. Por isso o app usa Random.secure().
/// Referência: CWE-338 (uso de PRNG criptograficamente fraco).
library;

const int _n = 624, _m = 397;
const int _mask32 = 0xFFFFFFFF;

class MT19937 {
  final List<int> _mt = List<int>.filled(_n, 0);
  int _i = _n;

  MT19937(int seed) {
    _mt[0] = seed & _mask32;
    for (var i = 1; i < _n; i++) {
      _mt[i] = (1812433253 * (_mt[i - 1] ^ (_mt[i - 1] >> 30)) + i) & _mask32;
    }
  }

  /// Cria um gerador a partir de um estado já conhecido (o "clone").
  MT19937.fromState(List<int> state) {
    assert(state.length == _n);
    _mt.setAll(0, state);
    _i = _n;
  }

  void _twist() {
    for (var i = 0; i < _n; i++) {
      final y = (_mt[i] & 0x80000000) | (_mt[(i + 1) % _n] & 0x7FFFFFFF);
      var v = _mt[(i + _m) % _n] ^ (y >> 1);
      if (y & 1 != 0) v ^= 0x9908B0DF;
      _mt[i] = v;
    }
    _i = 0;
  }

  int next() {
    if (_i >= _n) _twist();
    return temper(_mt[_i++]);
  }

  static int temper(int y) {
    y ^= y >> 11;
    y ^= (y << 7) & 0x9D2C5680;
    y ^= (y << 15) & 0xEFC60000;
    y ^= y >> 18;
    return y & _mask32;
  }

  /// Desfaz o "tempering": de uma saída volta ao valor interno do estado.
  static int untemper(int y) {
    y = _undoRight(y, 18);
    y = _undoLeft(y, 15, 0xEFC60000);
    y = _undoLeft(y, 7, 0x9D2C5680);
    y = _undoRight(y, 11);
    return y & _mask32;
  }

  static int _undoRight(int y, int s) {
    var r = y;
    for (var i = 0; i < 32 ~/ s + 1; i++) {
      r = y ^ (r >> s);
    }
    return r & _mask32;
  }

  static int _undoLeft(int y, int s, int mask) {
    var r = y;
    for (var i = 0; i < 32 ~/ s + 1; i++) {
      r = y ^ ((r << s) & mask);
    }
    return r & _mask32;
  }

  /// O ataque: 624 saídas observadas → gerador clonado.
  static MT19937 clonar(List<int> saidas) {
    assert(saidas.length == _n);
    return MT19937.fromState(saidas.map(untemper).toList());
  }
}

/// Transforma saídas de 32 bits em dezenas de 1 a 60 (de forma simples e
/// enviesada de propósito: é só para a demonstração).
List<int> dezenasDe(MT19937 g, int k) {
  final s = <int>{};
  while (s.length < k) {
    s.add(g.next() % 60 + 1);
  }
  return s.toList()..sort();
}

String _milhar(String inteiro) {
  final b = StringBuffer();
  for (var i = 0; i < inteiro.length; i++) {
    if (i > 0 && (inteiro.length - i) % 3 == 0) b.write('.');
    b.write(inteiro[i]);
  }
  return b.toString();
}

/// 1234567 → "1.234.567"
String inteiro(num n) {
  final s = n.round().abs().toString();
  return '${n < 0 ? '-' : ''}${_milhar(s)}';
}

/// 1234.5 → "R$ 1.234,50"
String reais(num v) {
  final neg = v < 0;
  final partes = v.abs().toStringAsFixed(2).split('.');
  return '${neg ? '-' : ''}R\$ ${_milhar(partes[0])},${partes[1]}';
}

/// 0.0123 → "1,23%"; valores muito pequenos em notação mais legível.
String pct(double p) {
  final v = p * 100;
  if (v >= 0.01 || v == 0)
    return '${v.toStringAsFixed(2).replaceAll('.', ',')}%';
  return '${v.toStringAsPrecision(2).replaceAll('.', ',')}%';
}

String dezena(int n) => n.toString().padLeft(2, '0');
String jogoTexto(List<int> d) => d.map(dezena).join(' - ');

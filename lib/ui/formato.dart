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

/// Valor grande do jeito que se fala: 117708999.9 → "R$ 117,7 milhões",
/// 130000000 → "R$ 130 milhões". Abaixo de 1 milhão, igual a [reais].
String reaisGrande(num v) {
  String curto(double x, String um, String varios) {
    var s = x.toStringAsFixed(1);
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    s = s.replaceAll('.', ',');
    return 'R\$ $s ${s == '1' ? um : varios}';
  }

  if (v >= 1e9) return curto(v / 1e9, 'bilhão', 'bilhões');
  if (v >= 1e6) return curto(v / 1e6, 'milhão', 'milhões');
  return reais(v);
}

const _semana = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// Para a leitura em voz: 130000000 → "130 milhões de reais".
String reaisFalado(num v) {
  if (v < 1e6) return reais(v);
  final s = reaisGrande(v).substring(3); // tira o "R$ "
  return '$s de reais';
}

/// Para a leitura em voz: DateTime(2026, 12, 6) → "domingo, 6 de dezembro".
String dataFalada(DateTime d) =>
    '${_semana[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]}';

/// DateTime(2026, 12, 6) → "domingo, 06/12/2026"
String dataComDia(DateTime d) =>
    '${_semana[d.weekday - 1]}, ${dezena(d.day)}/${dezena(d.month)}/${d.year}';

/// 0.0123 →"1,23%"; valores muito pequenos em notação mais legível.
String pct(double p) {
  final v = p * 100;
  if (v >= 0.01 || v == 0)
    return '${v.toStringAsFixed(2).replaceAll('.', ',')}%';
  return '${v.toStringAsPrecision(2).replaceAll('.', ',')}%';
}

String dezena(int n) => n.toString().padLeft(2, '0');
String jogoTexto(List<int> d) => d.map(dezena).join(' - ');

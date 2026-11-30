import 'package:flutter/material.dart';

import '../core/odds.dart';
import 'formato.dart';

class ChancesTab extends StatefulWidget {
  const ChancesTab({super.key});
  @override
  State<ChancesTab> createState() => _ChancesTabState();
}

class _ChancesTabState extends State<ChancesTab> {
  var _k = 6;
  var _anos = 10;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final h = horizonte(_k, _anos);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Chances por aposta', style: tt.titleMedium),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 18,
            headingRowHeight: 36,
            dataRowMinHeight: 30,
            dataRowMaxHeight: 34,
            columns: const [
              DataColumn(label: Text('Dez.')),
              DataColumn(label: Text('Preço'), numeric: true),
              DataColumn(label: Text('Sena 1 em'), numeric: true),
              DataColumn(label: Text('Quina 1 em'), numeric: true),
              DataColumn(label: Text('Quadra 1 em'), numeric: true),
            ],
            rows: [
              for (var k = minDezenas; k <= maxDezenas; k++)
                DataRow(
                  selected: k == _k,
                  onSelectChanged: (_) => setState(() => _k = k),
                  cells: [
                    DataCell(Text('$k')),
                    DataCell(Text(reais(preco(k)))),
                    DataCell(Text(inteiro(umEm(probAcertos(k, 6))))),
                    DataCell(Text(inteiro(umEm(probAcertos(k, 5))))),
                    DataCell(Text(inteiro(umEm(probAcertos(k, 4))))),
                  ],
                ),
            ],
          ),
        ),
        const Divider(height: 32),
        Text(
          'Jogando $_k dezenas em todo sorteio por $_anos ano(s)',
          style: tt.titleMedium,
        ),
        Slider(
          value: _anos.toDouble(),
          min: 1,
          max: 60,
          divisions: 59,
          label: '$_anos',
          onChanged: (v) => setState(() => _anos = v.round()),
        ),
        _linha('Apostas', inteiro(h.apostas)),
        _linha('Gasto total', reais(h.gasto)),
        _linha('Chance de ao menos uma sena', pct(h.chanceSena)),
        _linha(
          'Concursos com quina (esperado)',
          h.quinasEsperadas.toStringAsFixed(2),
        ),
        _linha(
          'Concursos com quadra (esperado)',
          h.quadrasEsperadas.toStringAsFixed(1),
        ),
        const SizedBox(height: 12),
        Text(
          'Marcar mais dezenas aumenta a chance na mesma proporção do preço: '
          'a chance por real gasto é sempre a mesma. Loteria tem valor esperado negativo.',
          style: tt.bodySmall,
        ),
      ],
    );
  }

  Widget _linha(String a, String b) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(a)),
        Text(b),
      ],
    ),
  );
}

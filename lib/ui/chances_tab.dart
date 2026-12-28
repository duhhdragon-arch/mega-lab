import 'package:flutter/material.dart';

import '../core/odds.dart';
import 'formato.dart';
import 'pecas.dart';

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
    final tabela = Quadro(
      titulo: 'Chances por aposta',
      icone: Icons.percent,
      children: [
        const Text('Toque numa linha para usar nas contas.'),
        const SizedBox(height: 8),
        // Ocupa a largura toda; se não couber, rola para o lado.
        LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DataTable(
                columnSpacing: 18,
                horizontalMargin: 8,
                showCheckboxColumn: false,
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
          ),
        ),
      ],
    );
    final contas = Quadro(
      titulo: 'Jogando $_k dezenas em todo sorteio por $_anos ano(s)',
      icone: Icons.calendar_month_outlined,
      children: [
        Slider(
          value: _anos.toDouble(),
          min: 1,
          max: 60,
          divisions: 59,
          label: '$_anos',
          onChanged: (v) => setState(() => _anos = v.round()),
        ),
        LinhaValor('Apostas', inteiro(h.apostas)),
        LinhaValor('Gasto total', reais(h.gasto)),
        LinhaValor('Chance de ao menos uma sena', pct(h.chanceSena)),
        LinhaValor(
          'Concursos com quina (esperado)',
          h.quinasEsperadas.toStringAsFixed(2).replaceAll('.', ','),
        ),
        LinhaValor(
          'Concursos com quadra (esperado)',
          h.quadrasEsperadas.toStringAsFixed(1).replaceAll('.', ','),
        ),
        const SizedBox(height: 12),
        Text(
          'Marcar mais dezenas aumenta a chance na mesma proporção do preço: '
          'a chance por real gasto é sempre a mesma. Loteria tem valor esperado negativo.',
          style: tt.bodySmall,
        ),
      ],
    );
    return Pagina(
      titulo: 'Chances',
      descricao: 'Mega-Sena, de 6 a 20 dezenas',
      principal: [tabela],
      lado: [contas],
      children: [tabela, contas],
    );
  }
}

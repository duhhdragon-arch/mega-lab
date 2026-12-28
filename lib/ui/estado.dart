import 'package:flutter/foundation.dart';

import '../core/loterias.dart';

/// Estado que mais de uma aba precisa ver. ValueNotifier avisa quem está
/// ouvindo quando o valor muda (a moldura do app troca de cor, por exemplo).

/// Loteria escolhida na aba Conferir.
final ValueNotifier<Loteria> loteriaNaTela = ValueNotifier(megaSena);

/// Loteria escolhida na aba Gerar.
final ValueNotifier<Loteria> loteriaNoGerar = ValueNotifier(megaSena);

/// Próximo concurso da Mega, lido pela aba Conferir ao abrir. A aba Gerar usa
/// para saber se é a Virada, sem pedir de novo à Caixa.
final ValueNotifier<Proximo?> proximoDaMega = ValueNotifier(null);

/// A Caixa respondeu na última busca? (null = ainda não perguntou)
final ValueNotifier<bool?> caixaRespondeu = ValueNotifier(null);

/// Aumentam quando a pessoa usa o atalho de teclado: Ctrl+G e F5.
final ValueNotifier<int> pedidoGerar = ValueNotifier(0);
final ValueNotifier<int> pedidoAtualizar = ValueNotifier(0);

/// Aumenta quando outra aba guarda um jogo para conferir: a aba Conferir
/// relê a lista do aparelho.
final ValueNotifier<int> meusJogosMudaram = ValueNotifier(0);

/// Volta tudo ao começo (usado ao apagar os dados do app).
void reiniciarEstado() {
  loteriaNaTela.value = megaSena;
  loteriaNoGerar.value = megaSena;
}

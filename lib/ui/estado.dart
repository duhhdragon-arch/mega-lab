import 'package:flutter/foundation.dart';

import '../core/loterias.dart';

/// Estado que mais de uma aba precisa ver. ValueNotifier avisa quem está
/// ouvindo quando o valor muda (a moldura do app troca de cor, por exemplo).

/// Loteria escolhida na aba Conferir.
final ValueNotifier<Loteria> loteriaNaTela = ValueNotifier(megaSena);

/// Loteria escolhida na aba Gerar.
final ValueNotifier<Loteria> loteriaNoGerar = ValueNotifier(megaSena);

/// Aumenta quando outra aba guarda um jogo para conferir: a aba Conferir
/// relê a lista do aparelho.
final ValueNotifier<int> meusJogosMudaram = ValueNotifier(0);

/// Volta tudo ao começo (usado ao apagar os dados do app).
void reiniciarEstado() {
  loteriaNaTela.value = megaSena;
  loteriaNoGerar.value = megaSena;
}

import 'package:flutter/material.dart';

import '../core/loterias.dart';

/// Cor de cada loteria, como nos volantes da lotérica: ajuda a pessoa a
/// saber, só de bater o olho, qual loteria está na tela.
Color corDa(Loteria l) => switch (l.id) {
  'megasena' => const Color(0xFF209869), // verde
  'quina' => const Color(0xFF3D2BA8), // roxo-azulado
  _ => const Color(0xFFB0198F), // magenta
};

/// Loteria escolhida na aba Conferir: o app inteiro pega a cor dela.
final ValueNotifier<Loteria> loteriaNaTela = ValueNotifier(megaSena);

/// Tema do app a partir de uma cor. "fidelity" mantém a cor viva (o padrão
/// do Material deixa tudo meio acinzentado) e ainda calcula as outras cores
/// com contraste suficiente para leitura, no claro e no escuro.
ThemeData temaDe(Color cor, Brightness b) {
  final cs = ColorScheme.fromSeed(
    seedColor: cor,
    brightness: b,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  return ThemeData(
    colorScheme: cs,
    useMaterial3: true,
    cardTheme: CardThemeData(
      elevation: 0,
      color: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      foregroundColor: cs.primary,
      titleTextStyle: TextStyle(
        color: cs.primary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

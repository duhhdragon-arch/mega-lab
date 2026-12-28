import 'package:flutter/material.dart';

import '../core/loterias.dart';

/// Cor de cada loteria, como nos volantes da lotérica: ajuda a pessoa a
/// saber, só de bater o olho, qual loteria está na tela.
Color corDa(Loteria l) => switch (l.id) {
  'megasena' => const Color(0xFF209869), // verde
  'quina' => const Color(0xFF3D2BA8), // roxo-azulado
  _ => const Color(0xFFB0198F), // magenta
};

/// Tema do app a partir de uma cor. "fidelity" mantém a cor viva (o padrão
/// do Material deixa tudo meio acinzentado) e ainda calcula as outras cores
/// com contraste suficiente para leitura, no claro e no escuro.
///
/// A hierarquia vem de camadas: fundo levemente tingido e quadros por cima.
/// Com [mesa] (janela de programa), tudo fica mais compacto e os quadros
/// ganham um contorno fino, como painéis; no celular, botões grandes.
ThemeData temaDe(Color cor, Brightness b, {bool mesa = false}) {
  final claro = b == Brightness.light;
  // Dourado para acerto e prêmio. A cor que o Material calcula para o verde
  // da Mega é um vermelho, e jogo premiado ficava com cara de erro.
  final cs =
      ColorScheme.fromSeed(
        seedColor: cor,
        brightness: b,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).copyWith(
        tertiary: claro ? const Color(0xFF8A5A00) : const Color(0xFFF5BF48),
        onTertiary: claro ? Colors.white : const Color(0xFF402D00),
        tertiaryContainer: claro
            ? const Color(0xFFFFDF9E)
            : const Color(0xFF5C4200),
        onTertiaryContainer: claro
            ? const Color(0xFF261A00)
            : const Color(0xFFFFDF9E),
      );
  final fundo = claro ? cs.surfaceContainerLow : cs.surface;
  final quadro = claro ? cs.surfaceContainerLowest : cs.surfaceContainer;
  final botao = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(mesa ? 8 : 16),
  );
  final alturaBotao = mesa ? 42.0 : 52.0;
  final borda = OutlineInputBorder(
    borderRadius: BorderRadius.circular(mesa ? 8 : 16),
    borderSide: BorderSide(color: cs.outlineVariant),
  );
  final base = ThemeData(colorScheme: cs, useMaterial3: true);
  final tt = base.textTheme;
  final textoBotao = tt.labelLarge?.copyWith(
    fontSize: mesa ? 14 : 16,
    fontWeight: FontWeight.w600,
  );
  return base.copyWith(
    scaffoldBackgroundColor: fundo,
    visualDensity: mesa ? VisualDensity.compact : base.visualDensity,
    textTheme: tt.copyWith(
      headlineSmall: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: tt.bodyMedium?.copyWith(height: 1.4),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: quadro,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(mesa ? 12 : 20),
        side: mesa
            ? BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6))
            : BorderSide.none,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: fundo,
      foregroundColor: cs.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge?.copyWith(
        color: cs.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: quadro,
      indicatorColor: cs.primaryContainer,
      elevation: 0,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? cs.onPrimaryContainer
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: Size(64, alturaBotao),
        shape: botao,
        textStyle: textoBotao,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: Size(64, alturaBotao),
        shape: botao,
        textStyle: textoBotao,
        side: BorderSide(color: cs.outlineVariant),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, mesa ? 38 : 48)),
        side: WidgetStatePropertyAll(BorderSide(color: cs.outlineVariant)),
        shape: WidgetStatePropertyAll(botao),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : quadro,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? cs.onPrimary
              : cs.onSurfaceVariant,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: claro ? cs.surfaceContainerLow : cs.surfaceContainerHigh,
      border: borda,
      enabledBorder: borda,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dividerTheme: DividerThemeData(color: cs.outlineVariant),
  );
}

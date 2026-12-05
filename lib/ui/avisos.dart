import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Aviso quando sai o resultado (ver ResultadoWorker.kt). Só no Android:
/// nas outras plataformas a tela esconde a opção.
class Avisos {
  static const _canal = MethodChannel('mega_lab/avisos');
  static bool get disponivel => !kIsWeb && Platform.isAndroid;

  /// (ligado, permissão de notificação concedida)
  static Future<(bool, bool)> estado() async {
    if (!disponivel) return (false, false);
    try {
      final m = await _canal.invokeMapMethod<String, bool>('estado');
      return (m?['ativo'] ?? false, m?['permitido'] ?? false);
    } on PlatformException {
      return (false, false);
    }
  }

  /// Pede a permissão (se precisar) e liga. true = ficou ligado.
  static Future<bool> ativar() async {
    if (!disponivel) return false;
    try {
      return await _canal.invokeMethod<bool>('ativar') ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> desativar() async {
    if (!disponivel) return;
    try {
      await _canal.invokeMethod('desativar');
    } on PlatformException {
      // nada a fazer
    }
  }
}

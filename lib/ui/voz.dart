import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Leitura em voz pelo leitor do próprio Android (ver MainActivity.kt).
/// Em outras plataformas não existe: a tela esconde o botão.
class Voz {
  static const _canal = MethodChannel('mega_lab/voz');
  static bool get disponivel => !kIsWeb && Platform.isAndroid;

  VoidCallback? aoTerminar;

  Voz() {
    if (disponivel) {
      _canal.setMethodCallHandler((call) async {
        if (call.method == 'fim') aoTerminar?.call();
      });
    }
  }

  /// true se começou a falar.
  Future<bool> falar(String texto) async {
    if (!disponivel) return false;
    try {
      return await _canal.invokeMethod<bool>('falar', {'texto': texto}) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> parar() async {
    if (!disponivel) return;
    try {
      await _canal.invokeMethod('parar');
    } on PlatformException {
      // nada a fazer
    }
  }

  void dispose() {
    aoTerminar = null;
    if (disponivel) _canal.setMethodCallHandler(null);
  }
}

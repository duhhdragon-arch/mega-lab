package br.duhh.mega_lab

import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * Leitura em voz do resultado, com o leitor de voz que já vem no Android
 * (sem biblioteca de terceiros). Canal "mega_lab/voz":
 *   falar(texto) -> true se começou; parar(); e avisa "fim" quando termina.
 */
class MainActivity : FlutterActivity() {
    private var tts: TextToSpeech? = null
    private var pronto = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mega_lab/voz")
        tts = TextToSpeech(this) { status ->
            pronto = status == TextToSpeech.SUCCESS
            if (pronto) {
                tts?.language = Locale("pt", "BR")
                tts?.setSpeechRate(0.85f) // um pouco mais devagar
            }
        }
        tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) {}
            override fun onDone(id: String?) = avisaFim(canal)
            @Deprecated("Deprecated in Java")
            override fun onError(id: String?) = avisaFim(canal)
            override fun onStop(id: String?, interrupted: Boolean) = avisaFim(canal)
        })
        canal.setMethodCallHandler { call, result ->
            when (call.method) {
                "falar" -> {
                    val texto = call.argument<String>("texto")
                    if (!pronto || texto.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        // Limite do Android para uma fala.
                        val t = texto.take(TextToSpeech.getMaxSpeechInputLength())
                        val ok = tts?.speak(t, TextToSpeech.QUEUE_FLUSH, null, "resultado")
                        result.success(ok == TextToSpeech.SUCCESS)
                    }
                }
                "parar" -> {
                    tts?.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun avisaFim(canal: MethodChannel) {
        runOnUiThread { canal.invokeMethod("fim", null) }
    }

    override fun onDestroy() {
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }
}

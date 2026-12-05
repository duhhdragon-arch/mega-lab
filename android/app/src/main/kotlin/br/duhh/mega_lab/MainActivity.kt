package br.duhh.mega_lab

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.core.app.ActivityCompat
import java.util.Locale

/**
 * Leitura em voz do resultado, com o leitor de voz que já vem no Android
 * (sem biblioteca de terceiros). Canal "mega_lab/voz":
 *   falar(texto) -> true se começou; parar(); e avisa "fim" quando termina.
 */
class MainActivity : FlutterActivity() {
    private var tts: TextToSpeech? = null
    private var pronto = false

    /** Resposta pendente do "ativar" enquanto o Android pergunta a permissão. */
    private var pedidoAviso: MethodChannel.Result? = null
    private val codigoPermissao = 42

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        configurarAvisos(flutterEngine)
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

    /**
     * Canal "mega_lab/avisos": estado() -> {ativo, permitido}; ativar() pede
     * a permissão de notificação (Android 13+) e agenda a checagem, devolve
     * true se ficou ligado; desativar() cancela tudo.
     */
    private fun configurarAvisos(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "mega_lab/avisos")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "estado" -> result.success(
                        mapOf(
                            "ativo" to ResultadoWorker.agendado(this),
                            "permitido" to ResultadoWorker.podeNotificar(this),
                        ),
                    )
                    "ativar" -> {
                        if (ResultadoWorker.podeNotificar(this)) {
                            ResultadoWorker.agendar(this)
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pedidoAviso?.success(false) // pedido antigo sem resposta
                            pedidoAviso = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                codigoPermissao,
                            )
                        } else {
                            result.success(false)
                        }
                    }
                    "desativar" -> {
                        ResultadoWorker.cancelar(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != codigoPermissao) return
        val ok = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        if (ok) ResultadoWorker.agendar(this)
        pedidoAviso?.success(ok)
        pedidoAviso = null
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

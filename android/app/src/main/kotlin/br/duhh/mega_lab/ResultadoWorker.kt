package br.duhh.mega_lab

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.NumberFormat
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * Confere os jogos guardados quando sai um concurso novo e avisa por
 * notificação. Roda pelo WorkManager (do Google, junto do Android), que
 * respeita a bateria: só com internet e no ritmo que o sistema permitir.
 */
class ResultadoWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {

    companion object {
        private const val TRABALHO = "conferir_resultados"
        private const val CANAL = "resultados"
        private const val API = "https://servicebus2.caixa.gov.br/portaldeloterias/api/"
        private const val MAX_RESPOSTA = 512 * 1024 // a resposta real tem ~10 KB

        /** Preferências do Flutter (SharedPreferences do Dart grava aqui). */
        private const val PREFS_FLUTTER = "FlutterSharedPreferences"
        private const val CHAVE_JOGOS = "flutter.meus_jogos_v1"

        /** Preferências do aviso: último concurso já avisado de cada loteria. */
        private const val PREFS_AVISOS = "mega_lab_avisos"
        private const val CHAVE_ATIVO = "ativo"

        fun agendar(ctx: Context) {
            val pedido = PeriodicWorkRequestBuilder<ResultadoWorker>(4, TimeUnit.HOURS)
                .setConstraints(
                    Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build(),
                )
                .build()
            WorkManager.getInstance(ctx)
                .enqueueUniquePeriodicWork(TRABALHO, ExistingPeriodicWorkPolicy.KEEP, pedido)
            prefs(ctx).edit().putBoolean(CHAVE_ATIVO, true).apply()
        }

        fun cancelar(ctx: Context) {
            WorkManager.getInstance(ctx).cancelUniqueWork(TRABALHO)
            prefs(ctx).edit().clear().apply()
        }

        fun agendado(ctx: Context): Boolean = prefs(ctx).getBoolean(CHAVE_ATIVO, false)

        private fun prefs(ctx: Context) =
            ctx.getSharedPreferences(PREFS_AVISOS, Context.MODE_PRIVATE)

        fun podeNotificar(ctx: Context): Boolean =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                ContextCompat.checkSelfPermission(ctx, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
    }

    override fun doWork(): Result {
        val jogos = lerJogos()
        if (jogos.isEmpty()) return Result.success()
        val avisados = prefs(applicationContext)
        var falhou = false
        for ((l, lista) in jogos) {
            val json = try {
                baixar(l.id)
            } catch (e: Exception) {
                falhou = true
                continue
            }
            val sorteio = lerResultado(l, json) ?: continue
            val ultimo = avisados.getInt("ultimo_${l.id}", -1)
            avisados.edit().putInt("ultimo_${l.id}", maxOf(ultimo, sorteio.numero)).apply()
            // Primeira vez: só anota o concurso atual, para não avisar um antigo.
            if (ultimo == -1 || sorteio.numero <= ultimo) continue
            val res = conferir(l, sorteio.dezenas, lista, sorteio.rateio)
            notificar(l, sorteio.numero, textoAviso(l, res, ::reais))
        }
        return if (falhou) Result.retry() else Result.success()
    }

    /** Jogos guardados na aba Conferir. Revalida tudo: o arquivo é do app,
     *  mas não custa nada não confiar em dado lido do disco. */
    private fun lerJogos(): Map<LoteriaAviso, List<List<Int>>> {
        val raw = applicationContext.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE)
            .getString(CHAVE_JOGOS, null) ?: return emptyMap()
        return try {
            val obj = JSONObject(raw)
            LOTERIAS_AVISO.mapNotNull { l ->
                val arr = obj.optJSONArray(l.id) ?: return@mapNotNull null
                val lista = (0 until arr.length()).mapNotNull { i ->
                    arr.optJSONArray(i)?.let { j ->
                        runCatching { validarJogo(l, inteiros(j)) }.getOrNull()
                    }
                }
                if (lista.isEmpty()) null else l to lista
            }.toMap()
        } catch (e: Exception) {
            emptyMap()
        }
    }

    /** HTTPS com tempo e tamanho limitados: resposta estranha não trava o celular. */
    private fun baixar(id: String): JSONObject {
        val c = URL(API + id).openConnection() as HttpURLConnection
        try {
            c.connectTimeout = 15_000
            c.readTimeout = 15_000
            c.setRequestProperty("Accept", "application/json")
            if (c.responseCode != 200) error("HTTP ${c.responseCode}")
            val bytes = c.inputStream.use { it.readNBytesCompat(MAX_RESPOSTA + 1) }
            if (bytes.size > MAX_RESPOSTA) error("resposta grande demais")
            return JSONObject(String(bytes, Charsets.UTF_8))
        } finally {
            c.disconnect()
        }
    }

    private class Sorteio(val numero: Int, val dezenas: Set<Int>, val rateio: Map<Int, Double>)

    /** Mesmas validações de Resultado.fromCaixa: dado da rede não é confiável. */
    private fun lerResultado(l: LoteriaAviso, j: JSONObject): Sorteio? = try {
        val numero = j.getInt("numero")
        val dezenas = inteiros(j.getJSONArray("listaDezenas"))
        val ok = dezenas.size == l.sorteadas && dezenas.toSet().size == l.sorteadas &&
            dezenas.all { it in 1..l.maior } && numero > 0
        if (!ok) {
            null
        } else {
            val rateio = mutableMapOf<Int, Double>()
            val faixas = j.optJSONArray("listaRateioPremio") ?: JSONArray()
            for (i in 0 until faixas.length()) {
                val f = faixas.optJSONObject(i) ?: continue
                val acertos = Regex("""(\d+)""").find(f.optString("descricaoFaixa"))
                    ?.value?.toIntOrNull() ?: continue
                val valor = f.optDouble("valorPremio", 0.0)
                if (acertos in l.faixas && valor.isFinite() && valor >= 0) rateio[acertos] = valor
            }
            Sorteio(numero, dezenas.toSet(), rateio)
        }
    } catch (e: Exception) {
        null
    }

    private fun notificar(l: LoteriaAviso, concurso: Int, texto: String) {
        val ctx = applicationContext
        if (!podeNotificar(ctx)) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(CANAL, "Resultados", NotificationManager.IMPORTANCE_DEFAULT)
                    .apply { description = "Aviso quando sai o resultado dos seus jogos" },
            )
        }
        // FLAG_IMMUTABLE: nenhum outro app consegue trocar o destino deste toque.
        val abrir = PendingIntent.getActivity(
            ctx,
            0,
            Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val n = NotificationCompat.Builder(ctx, CANAL)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("${l.nome} · concurso $concurso")
            .setContentText(texto)
            .setStyle(NotificationCompat.BigTextStyle().bigText(texto))
            .setContentIntent(abrir)
            .setAutoCancel(true)
            .build()
        try {
            NotificationManagerCompat.from(ctx).notify(l.id.hashCode(), n)
        } catch (e: SecurityException) {
            // permissão retirada entre a checagem e o aviso: nada a fazer
        }
    }

    private fun reais(v: Double): String =
        NumberFormat.getCurrencyInstance(Locale("pt", "BR")).format(v)

    private fun inteiros(a: JSONArray): List<Int> =
        (0 until a.length()).map { a.get(it).toString().toInt() }
}

/** InputStream.readNBytes só existe no Android 13+; esta funciona em todos. */
private fun java.io.InputStream.readNBytesCompat(max: Int): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    val buf = ByteArray(8192)
    while (out.size() < max) {
        val n = read(buf, 0, minOf(buf.size, max - out.size()))
        if (n < 0) break
        out.write(buf, 0, n)
    }
    return out.toByteArray()
}

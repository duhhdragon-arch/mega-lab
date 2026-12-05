package br.duhh.mega_lab

/**
 * Conferência usada pelo aviso em segundo plano. É a mesma regra de
 * lib/core/loterias.dart (premiosDoJogo), em Kotlin, porque o aviso roda
 * sem abrir o Flutter. Sem nada de Android aqui: dá para testar na JVM.
 */
data class LoteriaAviso(
    val id: String,
    val nome: String,
    val maior: Int,
    val sorteadas: Int,
    val maxMarcadas: Int,
    val faixas: Map<Int, String>,
)

val LOTERIAS_AVISO = listOf(
    LoteriaAviso("megasena", "Mega-Sena", 60, 6, 20, mapOf(6 to "SENA", 5 to "QUINA", 4 to "QUADRA")),
    LoteriaAviso("quina", "Quina", 80, 5, 15, mapOf(5 to "QUINA", 4 to "QUADRA", 3 to "TERNO", 2 to "DUQUE")),
    LoteriaAviso("lotofacil", "Lotofácil", 25, 15, 20, (11..15).associateWith { "$it PONTOS" }),
)

/** Combinação C(n, k) em Long (os valores daqui cabem folgados). */
fun comb(n: Int, k: Int): Long {
    if (k < 0 || k > n) return 0
    val kk = minOf(k, n - k)
    var r = 1L
    for (i in 1..kk) r = r * (n - kk + i) / i
    return r
}

/** Jogo válido: dezenas distintas, na faixa e em quantidade permitida. */
fun validarJogo(l: LoteriaAviso, dezenas: List<Int>): List<Int>? {
    val d = dezenas.distinct().sorted()
    if (d.size != dezenas.size) return null
    if (d.size < l.sorteadas || d.size > l.maxMarcadas) return null
    if (d.any { it < 1 || it > l.maior }) return null
    return d
}

/** Prêmios por faixa (acertos -> quantidade) de um jogo de [k] dezenas. */
fun premiosDoJogo(l: LoteriaAviso, k: Int, acertos: Int): Map<Int, Long> =
    l.faixas.keys
        .associateWith { f -> comb(acertos, f) * comb(k - acertos, l.sorteadas - f) }
        .filterValues { it > 0 }

data class ResultadoJogo(val indice: Int, val acertos: Int, val premios: Map<Int, Long>, val valor: Double)

fun conferir(l: LoteriaAviso, sorteio: Set<Int>, jogos: List<List<Int>>, rateio: Map<Int, Double>) =
    jogos.mapIndexed { i, j ->
        val a = j.count { it in sorteio }
        val p = premiosDoJogo(l, j.size, a)
        ResultadoJogo(i + 1, a, p, p.entries.sumOf { (f, q) -> q * (rateio[f] ?: 0.0) })
    }

/** Texto da notificação. [reais] formata dinheiro (fica fora para testar). */
fun textoAviso(l: LoteriaAviso, res: List<ResultadoJogo>, reais: (Double) -> String): String {
    val ganhou = res.filter { it.premios.isNotEmpty() }
    if (ganhou.isEmpty()) {
        return if (res.size == 1) "Saiu o resultado. Seu jogo não foi premiado."
        else "Saiu o resultado. Nenhum dos seus ${res.size} jogos foi premiado."
    }
    val partes = ganhou.map { r ->
        val faixa = l.faixas[r.premios.keys.max()]!!
        val valor = if (r.valor > 0) " (${reais(r.valor)})" else ""
        "jogo ${r.indice} fez $faixa$valor"
    }
    return "Parabéns! Seu ${partes.joinToString("; ")}. Confira no app e leve o comprovante."
}

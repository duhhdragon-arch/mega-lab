package br.duhh.mega_lab

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Mesmos casos de test/conferir_test.dart: as duas conferências têm de bater. */
class ConferenciaTest {
    private val mega = LOTERIAS_AVISO.first { it.id == "megasena" }
    private val quina = LOTERIAS_AVISO.first { it.id == "quina" }
    private val lotofacil = LOTERIAS_AVISO.first { it.id == "lotofacil" }
    private val reais = { v: Double -> "R$ %.2f".format(v).replace('.', ',') }

    @Test fun combinacoes() {
        assertEquals(50_063_860L, comb(60, 6))
        assertEquals(24_040_016L, comb(80, 5))
        assertEquals(3_268_760L, comb(25, 15))
    }

    @Test fun premios() {
        assertEquals(mapOf(6 to 1L, 5 to 6L), premiosDoJogo(mega, 7, 6))
        assertTrue(premiosDoJogo(mega, 6, 3).isEmpty())
        assertEquals(mapOf(2 to 1L), premiosDoJogo(quina, 5, 2))
        assertEquals(mapOf(15 to 1L, 14 to 15L), premiosDoJogo(lotofacil, 16, 15))
    }

    @Test fun quadraComValor() {
        val sorteio = setOf(3, 29, 30, 39, 44, 51)
        val res = conferir(mega, sorteio, listOf(listOf(3, 29, 30, 39, 1, 2), listOf(7, 8, 9, 10, 11, 12)),
            mapOf(6 to 0.0, 5 to 40340.53, 4 to 818.19))
        assertEquals(818.19, res[0].valor, 1e-9)
        assertEquals("Parabéns! Seu jogo 1 fez QUADRA (R$ 818,19). Confira no app e leve o comprovante.",
            textoAviso(mega, res, reais))
    }

    @Test fun semPremio() {
        val res = conferir(mega, setOf(1, 2, 3, 4, 5, 6), listOf(listOf(7, 8, 9, 10, 11, 12)), emptyMap())
        assertEquals("Saiu o resultado. Seu jogo não foi premiado.", textoAviso(mega, res, reais))
    }

    @Test fun validacao() {
        assertNull(validarJogo(mega, listOf(1, 2, 3, 4, 5, 61)))
        assertNull(validarJogo(mega, listOf(1, 1, 2, 3, 4, 5)))
        assertNull(validarJogo(quina, listOf(1, 2, 3, 4)))
        assertEquals(listOf(1, 2, 3, 4, 5, 6), validarJogo(mega, listOf(6, 5, 4, 3, 2, 1)))
    }
}

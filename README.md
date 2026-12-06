# Mega Lab

[![Testes](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/testes.yml/badge.svg)](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/testes.yml)
[![CodeQL](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/codeql.yml/badge.svg)](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/codeql.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/duhhdragon-arch/mega-lab/badge)](https://scorecard.dev/viewer/?uri=github.com/duhhdragon-arch/mega-lab)

App Flutter que gera jogos da Mega-Sena com **aleatoriedade criptográfica**, evita padrões populares e mostra as **chances reais**. É um projeto educacional: loteria tem valor esperado negativo.

## Abas

| Aba | O que faz |
|---|---|
| **Conferir** | Confere seus jogos da **Mega-Sena, Quina e Lotofácil** no resultado oficial (API da Caixa): volante com números grandes, setas para andar entre concursos (teimosinha), prêmio aproximado por faixa (inclusive apostas com mais dezenas), leitura do resultado em voz e leitura do comprovante pela câmera (ML Kit, no próprio celular; a foto é apagada logo depois). Opção "Letra grande" no menu. Quadro "Cuidado com golpes". |
| **Gerar** | Sorteia de 6 a 15 dezenas com `Random.secure()` + Fisher-Yates sem viés. O filtro opcional descarta jogos com padrões populares e mostra um índice de popularidade de 0 a 100. Guarda os últimos 20 jogos. |
| **Simular** | Baixa os resultados oficiais da API da Caixa (cache local incremental, lotes paralelos, retry) e mostra quanto você teria gastado e ganhado nos últimos 100, 200, 1.000 ou todos os concursos. Trata apostas de 7+ dezenas (sena com 7 = 1 sena + 6 quinas). |
| **Chances** | Tabela exata de 6 a 20 dezenas (preço, sena, quina e quadra "1 em X") e horizonte de 1 a 60 anos jogando. |
| **Segurança** | Demonstração de ataque: clona um gerador Mersenne Twister (o `random` do Python) a partir de 624 saídas e prevê os próximos jogos. É o motivo de o app usar `Random.secure()` ([CWE-338](https://cwe.mitre.org/data/definitions/338.html)). |

## A ideia por trás

- Toda combinação tem a mesma chance: **1 em 50.063.860**. Números "quentes" ou "atrasados" não existem, porque cada sorteio é independente.
- Evitar padrões (datas, sequências, linhas do volante…) **não aumenta a chance de ganhar**. Só reduz a chance de dividir o prêmio se você ganhar.
- Marcar mais dezenas aumenta a chance na mesma proporção do preço: a chance por real gasto é constante.

## Rodar

```bash
flutter pub get
flutter test
flutter run            # Android ou Windows
```

A aba Simular não funciona no Flutter Web, porque a API da Caixa não envia cabeçalhos CORS.

## Validação

Os testes conferem a tabela oficial da Caixa (6 dezenas: 1 em 50.063.860 / 154.518 / 2.332; 20 dezenas: 1 em 1.292 / 81 / 13; preços R$ 42 e R$ 232.560), a distribuição do gerador, os padrões clássicos, a simulação com 7+ dezenas e o ataque ao Mersenne Twister. Cerca de 90% dos jogos aleatórios de 6 dezenas passam limpos pelo filtro.

## Próximas ideias

- Popularidade com dados reais (ganhadores de quadra × total apostado por concurso).
- Teste qui-quadrado no histórico, com gráfico.
- Modo bolão: jogos que não repetem quadras entre si.

## Licença

Todos os direitos reservados (ver `LICENSE`). O código está público para estudo e consulta.

Projeto educacional, sem ligação com a Caixa Econômica Federal. Os resultados vêm da API pública dos concursos.

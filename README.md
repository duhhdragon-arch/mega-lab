# Mega Lab

[![Testes](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/testes.yml/badge.svg)](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/testes.yml)
[![CodeQL](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/codeql.yml/badge.svg)](https://github.com/duhhdragon-arch/mega-lab/actions/workflows/codeql.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/duhhdragon-arch/mega-lab/badge)](https://scorecard.dev/viewer/?uri=github.com/duhhdragon-arch/mega-lab)

App Flutter que gera jogos da Mega-Sena com **aleatoriedade criptográfica**, foge dos números que todo mundo joga (**medido com dados da Caixa**) e mostra as **chances reais**. É um projeto educacional: loteria tem valor esperado negativo.

## Telas

No Windows, menu lateral, painéis lado a lado e atalhos: Ctrl+1 a Ctrl+7 trocam de tela, Ctrl+G gera, F5 atualiza. No celular, cinco abas; Bolão e o mapa ficam dentro de Gerar.

| Tela | O que faz |
|---|---|
| **Conferir** | Confere seus jogos da **Mega-Sena, Quina e Lotofácil** no resultado oficial (API da Caixa): volante com números grandes, setas para andar entre concursos (teimosinha), prêmio aproximado por faixa (inclusive apostas com mais dezenas), leitura do resultado em voz e leitura do comprovante pela câmera (ML Kit, no próprio celular; a foto é apagada logo depois). Opção "Letra grande" no menu. Quadro "Cuidado com golpes". |
| **Gerar** | Sorteia de 6 a 15 dezenas, até 10 jogos por vez, com `Random.secure()` + Fisher-Yates sem viés. Aceita até 3 números da sorte e completa o resto. O filtro "Fugir da multidão" descarta desenhos no volante e fica com o quarto menos jogado das combinações. Na Mega da Virada, mostra o prazo e estima com quantas pessoas o prêmio seria dividido. Guarda os últimos 20 jogos. |
| **Bolão** | Jogos espalhados, divisão de cotas e um código SHA-256 que prova que a lista não mudou depois do sorteio. |
| **Simular** | Baixa os resultados oficiais da API da Caixa (cache local incremental, lotes paralelos, retry) e mostra quanto você teria gastado e ganhado nos últimos 100, 200, 1.000 ou todos os concursos. Trata apostas de 7+ dezenas (sena com 7 = 1 sena + 6 quinas). |
| **Chances** | Tabela exata de 6 a 20 dezenas (preço, sena, quina e quadra "1 em X") e horizonte de 1 a 60 anos jogando. |
| **O que o povo joga** | Mapa das 60 dezenas da Mega, da mais querida à mais esquecida, calculado com 2.026 concursos. |
| **Segurança** | Treino **Golpe ou verdade?**, teste qui-quadrado **O sorteio é honesto?** (Caixa × gerador seguro × gerador viciado) e demonstração de ataque: clona um gerador Mersenne Twister (o `random` do Python) a partir de 624 saídas e prevê os próximos jogos. É o motivo de o app usar `Random.secure()` ([CWE-338](https://cwe.mitre.org/data/definitions/338.html)). |

## A ideia por trás

- Toda combinação tem a mesma chance: **1 em 50.063.860**. Números "quentes" ou "atrasados" não existem, porque cada sorteio é independente.
- Evitar padrões (datas, sequências, linhas do volante…) **não aumenta a chance de ganhar**. Só reduz a chance de dividir o prêmio se você ganhar.
- Marcar mais dezenas aumenta a chance na mesma proporção do preço: a chance por real gasto é constante.

## Popularidade medida

A Caixa publica a arrecadação e o número de quadras de cada concurso. Quando saem dezenas queridas, há mais quadras do que o acaso daria. Uma regressão separa o peso de cada dezena, e a previsão foi testada em concursos que o modelo não viu:

- nas quadras, correlação de 0,86 entre o previsto e o que aconteceu;
- na sena, os sorteios do quinto mais popular tiveram 1,77 vez os ganhadores esperados ao acaso; os do quinto menos popular, 0,62.

Isso mede gente, não bolas: a chance de um jogo sair não muda. Método, tabelas e limites em [docs/POPULARIDADE.md](docs/POPULARIDADE.md).

## Bolão: como a prova funciona

1. Antes do sorteio, o organizador manda no grupo o SHA-256 da lista (jogos, cotas e um segredo aleatório de 256 bits).
2. Depois, manda a lista com o segredo. O app de qualquer participante refaz o hash e compara.

É um esquema *commit-reveal*. Ele prova que a lista não mudou, **não** que a aposta foi paga.

## Segurança

O [modelo de ameaças](docs/MODELO_DE_AMEACAS.md) (STRIDE) descreve o que o app protege, as defesas e o que ainda está em aberto.

## Rodar

```bash
flutter pub get
flutter test
flutter run            # Android ou Windows
```

A aba Simular não funciona no Flutter Web, porque a API da Caixa não envia cabeçalhos CORS.

## Validação

Os testes conferem a tabela oficial da Caixa (6 dezenas: 1 em 50.063.860 / 154.518 / 2.332; 20 dezenas: 1 em 1.292 / 81 / 13; preços R$ 42 e R$ 232.560), a distribuição do gerador, os padrões clássicos, a simulação com 7+ dezenas, o ataque ao Mersenne Twister, o hash do bolão (contra o `hashlib` do Python), a popularidade medida, a conta da divisão do prêmio (contra simulação), o qui-quadrado (contra valores de tabela) e o contraste das cores. Cerca de 90% dos jogos aleatórios de 6 dezenas não têm padrão nenhum.

## Próximas ideias

- Popularidade medida também para Quina e Lotofácil.
- Efeito dos desenhos no volante, medido como o das dezenas.
- QR Code para conferir o bolão sem copiar e colar.
- Qui-quadrado também para Quina e Lotofácil.

## Licença

Todos os direitos reservados (ver `LICENSE`). O código está público para estudo e consulta.

Projeto educacional, sem ligação com a Caixa Econômica Federal. Os resultados vêm da API pública dos concursos.

# O que o povo joga: como o app mede

A chance de um jogo da Mega-Sena sair é sempre 1 em 50.063.860. O que muda de um jogo para outro é **com quantas pessoas dividir** se ele sair. Este documento explica como o app estima isso e até onde a estimativa vai.

## A ideia

A Caixa publica, em cada concurso, quanto arrecadou e quantas quadras pagou. Arrecadação dividida pelo preço dá o número de apostas. Se todos jogassem ao acaso, haveria 1 quadra a cada 2.332 apostas, fossem quais fossem as dezenas sorteadas.

Não é o que acontece. No concurso 2945 saiu `01 02 03 07 27 33`, e houve 10.041 quadras onde o acaso daria uns 3.570: muita gente joga data de aniversário. Dezenas queridas fazem as quadras subirem, e dezenas esquecidas fazem cair.

## A conta

1. Para cada concurso, `y = ln(quadras pagas ÷ quadras esperadas)`.
2. Regressão ridge: `y = nível da época + soma dos efeitos das 6 dezenas sorteadas`. O nível é refeito a cada 250 concursos, para absorver mudanças de hábito.
3. A quadra usa 4 das 6 dezenas sorteadas, então mostra 4/6 do efeito. O peso na sena é `exp(efeito × 6/4)`.
4. Os pesos são ajustados para que a média dos 50.063.860 jogos possíveis seja 1.

A popularidade de um jogo é o produto dos pesos das dezenas. O índice de 0 a 100 da tela é a posição dele na fila de todos os jogos possíveis.

O preço da aposta sai dos próprios dados: a arrecadação é sempre múltipla dele, então o maior divisor comum de concursos vizinhos entrega o preço de cada época.

## Funciona?

Dados: 2.026 concursos, do 1037 (2009) ao 3099 (15/12/2026). Antes disso a Caixa não publica a arrecadação.

**Em concursos que o modelo nunca viu.** Treinado até o concurso 2699 e testado nos 400 seguintes, a correlação entre o previsto e o que aconteceu foi de 0,86 na quadra (R² 0,73) e 0,65 na quina.

**Na sena**, com validação cruzada em 10 partes (cada concurso previsto por um modelo que não o viu):

| Popularidade prevista | Ganhadores | Se fosse ao acaso | Razão real | Razão do modelo |
|---|---:|---:|---:|---:|
| 1º quinto (esquecidos) | 84 | 134,9 | 0,62 | 0,56 |
| 2º quinto | 109 | 150,0 | 0,73 | 0,77 |
| 3º quinto | 108 | 128,1 | 0,84 | 0,93 |
| 4º quinto | 114 | 129,9 | 0,88 | 1,15 |
| 5º quinto (queridos) | 275 | 155,1 | 1,77 | 1,65 |
| **Total** | **690** | **698,1** | | |

**O gosto muda pouco.** Os pesos medidos na primeira e na segunda metade dos concursos têm correlação de 0,96.

## Limites

- **Não prevê sorteio.** O globo não sabe o que foi apostado. Dezena esquecida sai tanto quanto dezena querida.
- **Não deixa a loteria vantajosa.** O valor esperado continua negativo. A conta só muda o tamanho da fatia no caso raríssimo de ganhar.
- **Mede dezenas, não desenhos.** `10 20 30 40 50 60` só tem dezena pouco jogada, e mesmo assim muita gente marca a coluna. Por isso o filtro de padrões (`patterns.dart`) continua valendo, e jogo com padrão nunca recebe índice abaixo de 60.
- **Na Virada a margem é larga.** São só 17 edições. A soma bate (135 ganhadores, 120 pelo modelo), mas 52 deles vieram de uma única edição, a de 2018. Nas sete últimas houve 32 ganhadores onde o modelo esperava 58. O número de "pessoas para dividir" na tela é ordem de grandeza, e pode estar alto.
- **Se todos usassem o mesmo filtro**, os jogos esquecidos deixariam de ser. O app sorteia entre 12,5 milhões de combinações para não criar uma multidão nova.

## Refazer

```bash
python tool/popularidade.py baixar concursos.jsonl
python tool/popularidade.py medir concursos.jsonl lib/core/popularidade.dart
```

Precisa do `numpy`. O download leva uns 40 minutos, no ritmo de 2 pedidos por segundo que a Caixa aceita, e continua de onde parou.

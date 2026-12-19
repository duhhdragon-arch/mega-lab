# Mega Lab: notas para o Claude Code

App Flutter (Android e Windows) que gera e confere jogos da Mega-Sena, Quina e Lotofácil.
Projeto educacional: o app nunca promete aumentar a chance de ganhar. Visão geral no `README.md`,
ameaças em `docs/MODELO_DE_AMEACAS.md`.

## Estrutura
- `lib/core/`: regras e contas puras, testadas em `test/` (sem Flutter na lógica).
  - `generator.dart`: `sortear` (Random.secure + Fisher-Yates), `gerarJogo` (filtro de padrões),
    `sortearMaisAltas` (opção de números acima de 31).
  - `patterns.dart`: padrões populares e índice de popularidade 0 a 100.
  - `loterias.dart`: regras de cada loteria e API da Caixa.
- `lib/ui/`: uma aba por arquivo (`gerar_tab.dart`, `conferir_tab.dart`, ...), peças em `pecas.dart`.

## Mais números acima de 31 (aba Gerar)
- Chave "Mais números acima de 31", desligada por padrão, só na Mega e na Quina
  (`temDezenasAltas`: a Lotofácil vai até 25, então a chave some lá).
- Com ela, o jogo tem mais da metade das dezenas acima de 31 (`minimoAltas(k) = k ~/ 2 + 1`;
  Mega com 6 = pelo menos 4). Feito por rejeição sobre `sortear`, então cada jogo aceito
  continua uniforme e com a mesma chance (1 em 50.063.860 na Mega). Cerca de 30% dos jogos
  da Mega passam de primeira.
- O texto da chave diz que a chance de ganhar não muda, só a de dividir o prêmio
  (datas de aniversário vão até 31). Manter esse aviso em qualquer mudança.
- O resultado mostra "N de K dezenas acima de 31". Testes no grupo
  "Mais números acima de 31" em `test/widget_test.dart`.

## Regras do projeto
- Nunca trocar `Random.secure()` por `Random()` fora dos testes (ver aba Segurança, CWE-338).
- Nenhum texto do app pode sugerir número "quente", "atrasado" ou chance maior.
- Antes de entregar: `flutter analyze --no-fatal-infos` e `flutter test` (o CI roda os dois no main e em PR).

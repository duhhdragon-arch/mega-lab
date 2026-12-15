# Modelo de ameaças do Mega Lab

Revisado em 15/12/2026. Método: diagrama de fluxo de dados + STRIDE, com as quatro perguntas do [Threat Modeling Manifesto](https://www.threatmodelingmanifesto.org/): o que estamos fazendo, o que pode dar errado, o que vamos fazer a respeito e se fizemos um bom trabalho.

## 1. O que é o sistema

App Flutter para Android e Windows. Não tem servidor próprio, conta, login, anúncio nem telemetria, e não movimenta dinheiro.

```mermaid
flowchart LR
    P([Pessoa])
    G([Grupo de mensagens])
    C[API da Caixa]
    subgraph Aparelho
        A[Mega Lab]
        D[(Dados do app)]
        F[Câmera + ML Kit]
        W[Aviso em segundo plano]
    end
    P --> A
    A <--> D
    F --> A
    D --> W
    C -- "HTTPS" --> A
    C -- "HTTPS" --> W
    A -- "código e lista do bolão (copiar)" --> G
    G -- "mensagens coladas" --> A
```

**Fronteiras de confiança** (onde o dado muda de mãos e precisa ser validado):

1. Internet → app: respostas da API da Caixa.
2. Grupo de mensagens → app: código e lista de bolão colados.
3. Câmera → app: texto lido do comprovante.
4. Disco → app: dados gravados antes.
5. Repositório → app instalado: dependências, CI e chave de assinatura.

## 2. O que vale proteger

| Ativo | Por quê |
|---|---|
| Resultado mostrado | Um "não premiado" falso pode fazer alguém jogar fora um bilhete premiado |
| Integridade do bolão | É dinheiro de várias pessoas |
| Segredo do bolão | Antes da revelação, protege jogos e nomes |
| Foto do comprovante | O bilhete é ao portador, e o comprovante digital traz dados pessoais |
| Jogos e nomes guardados | Privacidade |
| Chave de assinatura Android | Quem a tiver publica uma "atualização" aceita pelo celular |

## 3. O que pode dar errado (STRIDE)

Risco = o que sobra depois da defesa.

| # | Tipo | Ameaça | Defesa atual | Risco |
|---|---|---|---|---|
| 1 | Spoofing (falsificação) | Servidor falso se passa pela API da Caixa | HTTPS com validação de certificado do sistema, endereço fixo no código | Baixo |
| 2 | Spoofing | App falso "Mega Lab" circula em grupos | Release assinado com chave própria; o app avisa que não é da Caixa | Médio |
| 3 | Tampering (adulteração) | Organizador troca jogo ou cota depois do sorteio | Código SHA-256 enviado antes (commit-reveal) | Baixo, se o código chegou antes |
| 4 | Tampering | Lista colada traz nome com quebra de linha, caractere invisível ou texto invertido (bidi) | `limparNome` e leitura estrita; a tela mostra o que foi lido, não o texto colado | Baixo |
| 5 | Tampering | Resposta da API com dezenas ou valores absurdos | Validação de quantidade, faixa e repetição no Dart e no Kotlin | Baixo |
| 6 | Tampering | Dado local corrompido ou alterado | Tudo é revalidado ao carregar; item inválido é descartado | Baixo |
| 7 | Tampering | Dependência ou action comprometida | `pubspec.lock` com hash, actions fixadas por commit, Dependabot, CodeQL (Kotlin e workflows), Scorecard | Médio |
| 8 | Repudiation (repúdio) | Organizador nega ter mandado o código | A prova é a mensagem no grupo, com data e autor | Médio |
| 9 | Information disclosure (vazamento) | Alguém descobre a lista pelo código, testando combinações | Segredo aleatório de 256 bits dentro do hash | Muito baixo |
| 10 | Information disclosure | Foto do comprovante fica no aparelho ou sai dele | Leitura no próprio celular (ML Kit) e foto apagada em seguida | Baixo |
| 11 | Information disclosure | Jogos, nomes e segredos vão para o backup do Android | Nenhuma: `allowBackup` está no padrão (ligado) | **Baixo, em aberto** |
| 12 | Denial of service (negação) | API fora do ar ou lenta | Tempo limite, novas tentativas, cache e mensagem clara | Baixo |
| 13 | Denial of service | Resposta gigante esgota a memória | Limite de 512 KB no Kotlin; **no Dart não há limite** | **Baixo, em aberto** |
| 14 | Elevation of privilege (privilégio) | Outro app usa o aviso para abrir algo em nome do Mega Lab | `PendingIntent` imutável; só a tela principal é exportada | Baixo |
| 15 | Elevation of privilege | Chave de assinatura vaza | Fora do repositório; sem a chave, o release sai sem assinatura, nunca com a de debug | Baixo em chance, alto em impacto |

## 4. Decisões

- **O código do bolão não prova que a aposta foi paga.** Ele prova só que a lista não mudou. A tela diz isso e recomenda o Bolão Caixa, com recibo por cota.
- **A mensagem com a lista não repete o código.** Se repetisse, quem confere poderia colar a mesma mensagem nos dois campos e "confirmar" uma lista adulterada.
- **Sem certificate pinning.** O app não envia segredo nem credencial à API. Fixar o certificado de um servidor de terceiros faria o app parar de conferir resultados quando a Caixa trocasse o dela.
- **Dados locais sem criptografia extra.** A área do app já é isolada pelo Android. Quem tem root ou a sessão do Windows aberta leria também a chave.
- **Passar no qui-quadrado não é ser seguro.** O app usa `Random.secure()`. A aba Segurança mostra um gerador que tem boa estatística e mesmo assim é previsível.

## 5. Em aberto

| Ação | Cobre | Observação |
|---|---|---|
| Decidir sobre `android:allowBackup` | 11 | Desligar protege os segredos, mas quem trocar de celular perde os jogos. Meio-termo: regras que excluem só os bolões |
| Limitar o tamanho da resposta no Dart | 13 | Igual ao que o Kotlin já faz |
| Publicar o hash SHA-256 do APK em cada versão | 2 | Permite conferir o arquivo baixado |
| Guardar uma cópia de segurança da chave de assinatura | 15 | Perder a chave impede atualizar o app já instalado |

## 6. Fora do escopo

Aparelho com root ou malware, invasão da própria Caixa, e golpes fora do app. Para o último, o treino "Golpe ou verdade?" ajuda a pessoa, mas não é uma barreira técnica.

## Quando revisar

Ao criar nova entrada de dados, nova permissão Android, nova dependência com acesso à rede ou qualquer envio de dados para fora do aparelho.

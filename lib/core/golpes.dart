/// Casos do treino "Golpe ou verdade?". São todos fictícios; os endereços
/// usam .example, terminação reservada que nunca leva a um site de verdade.
library;

import 'dart:math';

class CasoGolpe {
  final String canal; // onde a situação acontece
  final String texto;
  final bool golpe;
  final String explicacao;
  const CasoGolpe(this.canal, this.texto, this.golpe, this.explicacao);
}

const casosGolpe = [
  CasoGolpe(
    'WhatsApp, número desconhecido',
    'Parabéns! Seu número foi sorteado na Mega da Virada. Para liberar o '
        'prêmio de R\$ 85.000, faça um PIX de R\$ 149,90 da taxa de cartório.',
    true,
    'Prêmio de loteria não tem taxa para liberar, e a Caixa não avisa '
        'ganhador por mensagem. Pagar para receber é o golpe da taxa '
        'antecipada.',
  ),
  CasoGolpe(
    'Na lotérica',
    'A atendente vende uma cota do Bolão Caixa e entrega um recibo impresso '
        'só da sua cota.',
    false,
    'É o bolão oficial: cada pessoa recebe o recibo da própria cota e não '
        'depende do organizador para receber.',
  ),
  CasoGolpe(
    'Grupo de WhatsApp',
    'Bolão da Virada com 500 jogos! Últimas 3 cotas, só até as 18h. '
        'Manda o PIX e depois eu envio a lista dos jogos.',
    true,
    'Pressa, escassez e "depois eu mando" são sinais clássicos. Sem recibo '
        'da cota ou lista fechada antes do sorteio, nada prova que a '
        'aposta existe.',
  ),
  CasoGolpe(
    'SMS',
    'CAIXA: prêmio pendente de resgate. Acesse '
        'loterias-caixa.premio-liberado.example e confirme seus dados.',
    true,
    'Leia o endereço de trás para frente: o dono do site é o que vem logo '
        'antes da terminação. Aqui é "premio-liberado", e "caixa" é só '
        'enfeite.',
  ),
  CasoGolpe(
    'Notificação do Mega Lab',
    'Saiu o resultado. Nenhum dos seus 2 jogos foi premiado.',
    false,
    'É o aviso deste app sobre os jogos que você mesmo guardou. Ele não pede '
        'dinheiro, senha nem clique em link.',
  ),
  CasoGolpe(
    'Na rua',
    'Um senhor simples diz que ganhou na loteria, mas não pode receber. '
        'Oferece o bilhete por R\$ 5.000, e um homem bem vestido ao lado '
        'confirma que é premiado.',
    true,
    'É o golpe do bilhete premiado. O "homem bem vestido" é cúmplice. '
        'Ninguém precisa vender um bilhete premiado.',
  ),
  CasoGolpe(
    'Dica de um amigo',
    'Escreve seu nome completo e CPF no verso do bilhete de papel assim que '
        'comprar.',
    false,
    'Boa dica. O bilhete vale para quem estiver com ele; com seus dados no '
        'verso, fica muito mais difícil outra pessoa receber no seu lugar.',
  ),
  CasoGolpe(
    'Anúncio em rede social',
    'Nossa inteligência artificial analisou todos os concursos e acerta a '
        'quina em 87% das vezes. Assine por R\$ 39,90 ao mês.',
    true,
    'Cada sorteio é independente: o histórico não ajuda a prever o próximo. '
        'Se funcionasse, ninguém venderia por R\$ 39,90.',
  ),
  CasoGolpe(
    'Ligação',
    'Aqui é da Caixa. Seu prêmio está bloqueado. Para confirmar que é você, '
        'me diga o código de 6 números que chegou por SMS.',
    true,
    'O código é a chave da sua conta (segundo fator). Quem pede o código está '
        'tentando entrar nela agora. Desligue e nunca informe.',
  ),
  CasoGolpe(
    'Na agência da Caixa',
    'Para pagar um prêmio alto, o funcionário pede o bilhete original e um '
        'documento com CPF.',
    false,
    'É o procedimento normal. A diferença está em quem procurou quem: foi '
        'você que foi até a agência.',
  ),
  CasoGolpe(
    'Mensagem de um "vendedor"',
    'Vi que você acertou a quadra! Me manda uma foto do bilhete, frente e '
        'verso, que eu adianto o valor para você.',
    true,
    'A foto mostra os códigos que identificam o bilhete. Com ela dá para '
        'montar uma falsificação ou aplicar golpe em seu nome.',
  ),
  CasoGolpe(
    'Link num grupo',
    'Baixe o app oficial da Mega da Virada aqui: mega-virada.example/app.apk. '
        'Se aparecer aviso de segurança, é só permitir.',
    true,
    'App oficial vem da loja. Um APK de fora que pede para ignorar o aviso do '
        'Android pode ler suas mensagens e o app do banco.',
  ),
  CasoGolpe(
    'Cartaz na lotérica',
    'O prêmio precisa ser retirado em até 90 dias depois do sorteio.',
    false,
    'É a regra. Depois de 90 dias o prêmio prescreve. Por isso vale conferir '
        'os bilhetes guardados na gaveta.',
  ),
];

/// Uma rodada: [n] casos sorteados, sempre com golpes e verdades misturados
/// (senão bastaria responder "golpe" em tudo).
List<CasoGolpe> novaRodada({int n = 8, Random? rng}) {
  final r = rng ?? Random();
  final golpes = casosGolpe.where((c) => c.golpe).toList()..shuffle(r);
  final verdades = casosGolpe.where((c) => !c.golpe).toList()..shuffle(r);
  final v = n ~/ 2 - r.nextInt(2);
  return [...verdades.take(v), ...golpes.take(n - v)]..shuffle(r);
}

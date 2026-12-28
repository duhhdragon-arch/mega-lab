"""Mede quais dezenas da Mega-Sena o povo mais joga, com dados da Caixa.

Ideia: a Caixa publica quanto arrecadou e quantas quadras pagou. Se todo mundo
jogasse ao acaso, as quadras seriam sempre ~1 para cada 2.332 apostas. Quando
saem dezenas queridas, aparecem mais quadras do que isso; quando saem dezenas
esquecidas, menos. Com milhares de concursos dá para separar o efeito de cada
dezena (regressão ridge do log da razão).

Isto NÃO prevê sorteio: mede gente, não bolas.

Uso:
  python tool/popularidade.py baixar concursos.jsonl   (~30 min, no ritmo da Caixa)
  python tool/popularidade.py medir concursos.jsonl [lib/core/popularidade.dart]
"""
import json
import math
import os
import sys
import time
import urllib.request

import numpy as np

API = 'https://servicebus2.caixa.gov.br/portaldeloterias/api/megasena/'
TOTAL = math.comb(60, 6)
P = {4: math.comb(6, 4) * math.comb(54, 2) / TOTAL,
     5: math.comb(6, 5) * 54 / TOTAL,
     6: 1 / TOTAL}
RIDGE = 2.0
# Preços da aposta simples desde que a Caixa publica a arrecadação.
PRECOS = (1.5, 1.75, 2.0, 2.5, 3.5, 4.5, 5.0, 6.0)


def pedir(n):
    for t in range(8):
        try:
            r = urllib.request.Request(API + str(n), headers={
                'Accept': 'application/json', 'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(r, timeout=20) as f:
                return json.loads(f.read(1 << 20))
        except Exception as e:
            time.sleep(15 * (t + 1) if getattr(e, 'code', 0) in (403, 429) else 5)
    return None


def baixar(arq):
    """Baixa o que falta, 2 por segundo (acima disso a Caixa bloqueia)."""
    tem = set()
    if os.path.exists(arq):
        with open(arq, encoding='utf-8') as f:
            tem = {json.loads(l)['numero'] for l in f}
    ultimo = pedir('')['numero']
    with open(arq, 'a', encoding='utf-8') as f:
        for n in range(ultimo, 0, -1):
            if n in tem:
                continue
            t0 = time.time()
            j = pedir(n)
            if j is None:
                print('não veio:', n)
                continue
            f.write(json.dumps({
                'numero': j['numero'], 'data': j['dataApuracao'],
                'dezenas': [int(x) for x in j['listaDezenas']],
                'arrecadado': j.get('valorArrecadado'),
                'faixas': [[x['faixa'], x['numeroDeGanhadores'], x['valorPremio']]
                           for x in j.get('listaRateioPremio') or []],
            }) + '\n')
            f.flush()
            time.sleep(max(0, 0.5 - (time.time() - t0)))


def precos(cs):
    """Preço da aposta em cada concurso, tirado dos próprios dados: a
    arrecadação é sempre múltipla do preço, então o maior divisor comum de
    concursos vizinhos é o preço. Perto de um reajuste, um dos lados acerta.
    Devolve 0 quando não dá um preço conhecido (o concurso fica de fora)."""
    cent = [round(c['arrecadado'] * 100) for c in cs]
    p = []
    for i in range(len(cs)):
        lados = (math.gcd(*cent[max(0, i - 8):i + 1]) / 100,
                 math.gcd(*cent[i:i + 9]) / 100)
        p.append(max((x for x in lados if x in PRECOS), default=0))
    return np.array(p)


def limpo(d):
    """Mesmos padrões de lib/core/patterns.dart, para a aposta de 6."""
    d = sorted(d)
    seg = maior = 1
    for a, b in zip(d, d[1:]):
        seg = seg + 1 if b == a + 1 else 1
        maior = max(maior, seg)
    cont = lambda f: max(sum(f(x) == f(y) for y in d) for x in d)
    return not (d[-1] <= 31 or maior >= 3
                or len({b - a for a, b in zip(d, d[1:])}) == 1
                or cont(lambda n: (n - 1) // 10) >= 4
                or cont(lambda n: (n - 1) % 10) >= 4
                or sum(n % 5 == 0 for n in d) >= 4
                or sum(n % 2 for n in d) in (0, 6))


def ler(arq):
    with open(arq, encoding='utf-8') as f:
        cs = {c['numero']: c for c in map(json.loads, f)}
    cs = [cs[n] for n in sorted(cs)]
    cs = [c for c in cs if (c['arrecadado'] or 0) > 0 and len(set(c['dezenas'])) == 6]
    preco = precos(cs)
    ok = preco > 0
    print('concursos com arrecadação:', len(cs), '· preço reconhecido em', ok.sum())
    vals, qts = np.unique(preco[ok], return_counts=True)
    print('preços:', dict(zip(vals.tolist(), qts.tolist())))
    cs = [c for c, o in zip(cs, ok) if o]
    X = np.zeros((len(cs), 60))
    for i, c in enumerate(cs):
        X[i, [d - 1 for d in c['dezenas']]] = 1
    apostas = np.array([c['arrecadado'] for c in cs]) / preco[ok]
    ganh = {7 - f: np.array([dict((x[0], x[1]) for x in c['faixas']).get(f, 0) for c in cs])
            for f in (1, 2, 3)}
    num = np.array([c['numero'] for c in cs])
    return cs, num, X, apostas, ganh, preco[ok]


def ajustar(X, y, bloco, ridge=RIDGE):
    """y = nível do bloco + soma dos efeitos das 6 dezenas (efeitos somam 0)."""
    niveis = np.unique(bloco)
    B = (bloco[:, None] == niveis[None, :]).astype(float)
    A = np.hstack([X - 0.1, B])
    R = np.diag([ridge] * 60 + [1e-6] * len(niveis))
    w = np.linalg.solve(A.T @ A + R, A.T @ y)
    b = w[:60]
    return b - b.mean()


def e6(pesos):
    """Soma, em todos os jogos de 6 dezenas, do produto dos pesos."""
    e = [1.0] + [0.0] * 6
    for p in pesos:
        for k in range(6, 0, -1):
            e[k] += p * e[k - 1]
    return e[6]


def normalizar(b):
    """Efeito na quadra → peso na sena. A quadra usa 4 das 6 dezenas
    sorteadas, então só mostra 4/6 do efeito. Depois ajusta para a média de
    todos os 50.063.860 jogos dar 1."""
    w = np.exp(b * 6 / 4)
    return w / (e6(w) / TOTAL) ** (1 / 6)


def medir(arq, dart=None):
    cs, num, X, apostas, ganh, preco = ler(arq)
    q = ganh[4] / (apostas * P[4])
    print('quadras pagas / esperadas: mediana %.2f, mín %.2f, máx %.2f'
          % (np.median(q), q.min(), q.max()))
    y = np.log(np.maximum(q, 0.05))
    bloco = num // 250

    # 1) Funciona em concurso que o modelo nunca viu? Treina no passado e
    #    prevê os 400 mais recentes.
    corte = num[-400]
    tr, te = num < corte, num >= corte
    b = ajustar(X[tr], y[tr], bloco[tr])
    prev = X[te] @ b
    r = np.corrcoef(prev, y[te])[0, 1]
    print('\nTeste no futuro (400 concursos nunca vistos)')
    print('  quadra: correlação %.3f · R² %.2f' % (r, r * r))
    q5 = ganh[5][te] / (apostas[te] * P[5])
    print('  quina:  correlação %.3f' % np.corrcoef(prev, np.log(np.maximum(q5, 0.05)))[0, 1])

    # 2) E na sena, que é o que interessa? Validação cruzada: cada concurso é
    #    previsto por um modelo que não o viu; depois compara com os ganhadores.
    lam = np.zeros(len(num))
    dobra = np.arange(len(num)) % 10
    for d in range(10):
        w = normalizar(ajustar(X[dobra != d], y[dobra != d], bloco[dobra != d]))
        lam[dobra == d] = np.exp(X[dobra == d] @ np.log(w))
    esp = apostas / TOTAL
    print('\nSena, por grupo de popularidade prevista (sem ver o concurso)')
    print('  grupo          popularidade  ganhadores  se fosse ao acaso  razão  modelo')
    ordem = np.argsort(lam)
    for i, g in enumerate(np.array_split(ordem, 5)):
        print('  %d (%s)%s %.2f %12d %18.1f %8.2f %7.2f' % (
            i + 1, ['esquecidos', 'poucos', 'médios', 'comuns', 'queridos'][i],
            ' ' * (12 - len(['esquecidos', 'poucos', 'médios', 'comuns', 'queridos'][i])),
            lam[g].mean(), ganh[6][g].sum(), esp[g].sum(),
            ganh[6][g].sum() / esp[g].sum(), (esp[g] * lam[g]).sum() / esp[g].sum()))
    print('  total: %d ganhadores, %.1f ao acaso, %.1f pelo modelo'
          % (ganh[6].sum(), esp.sum(), (esp * lam).sum()))

    # Só jogos sem padrão, que é o que o app gera. Muita aposta se concentra
    # em jogo com desenho, então aqui há menos ganhadores do que o modelo diz:
    # o fator corrige isso.
    lim = np.array([limpo(c['dezenas']) for c in cs])
    rng = np.random.default_rng(1)
    print('\nSena, só jogos sem padrão (%d concursos)' % lim.sum())
    idx = np.where(lim)[0]
    fator = lambda k: ganh[6][k].sum() / (esp[k] * lam[k]).sum()
    bs = [fator(rng.choice(idx, len(idx))) for _ in range(4000)]
    print('  fator de calibração: %.2f (95%%: %.2f a %.2f)' % (fator(idx), *np.quantile(bs, [.025, .975])))
    for nome, k in (('metade menos popular', idx[lam[idx] <= np.median(lam[idx])]),
                    ('metade mais popular', idx[lam[idx] > np.median(lam[idx])])):
        print('  %-21s popularidade %.2f · %d ganhadores · razão ao acaso %.2f'
              % (nome, lam[k].mean(), ganh[6][k].sum(), ganh[6][k].sum() / esp[k].sum()))
    k = np.where(~lim)[0]
    print('  %-21s popularidade %.2f · %d ganhadores · razão ao acaso %.2f'
          % ('com padrão', lam[k].mean(), ganh[6][k].sum(), ganh[6][k].sum() / esp[k].sum()))

    # 3) O gosto do povo muda com o tempo?
    meio = np.median(num)
    a, c = (ajustar(X[m], y[m], bloco[m]) for m in (num < meio, num >= meio))
    print('\nPrimeira metade × segunda metade: correlação %.3f' % np.corrcoef(a, c)[0, 1])

    print('\nMega da Virada')
    for c, l, a, g in zip(cs, lam, apostas, ganh[6]):
        if c['data'][:5] in ('31/12', '01/01'):
            print('  %d %s %s apostas %.0f mi · ganhadores %d · modelo %.1f · acaso %.1f'
                  % (c['numero'], c['data'], c['dezenas'], a / 1e6, g, a / TOTAL * l, a / TOTAL))

    b = ajustar(X, y, bloco)
    w = normalizar(b)
    ord_ = np.argsort(-w)
    print('\nMais jogadas: ', [(int(i) + 1, round(float(w[i]), 2)) for i in ord_[:12]])
    print('Menos jogadas:', [(int(i) + 1, round(float(w[i]), 2)) for i in ord_[-12:]])

    rng = np.random.default_rng(2027)
    lw = np.log(w)
    am = np.exp(np.array([lw[rng.choice(60, 6, replace=False)].sum() for _ in range(300000)]))
    print('média de m nos jogos ao acaso: %.3f (deve dar 1)' % am.mean())
    qs = np.quantile(am, np.arange(0.05, 1, 0.05))
    linhas = ['// TABELA-INICIO (gerada por tool/popularidade.py com %d concursos, %d a %d)'
              % (len(cs), num.min(), num.max()),
              '/// Peso de cada dezena, de 1 a 60. Jogo = produto dos pesos.',
              'const pesosMega = <double>[']
    linhas += ['  ' + ', '.join('%.3f' % x for x in w[i:i + 10]) + ', //' for i in range(0, 60, 10)]
    linhas += ['];', '', '/// Popularidade dos jogos possíveis, de 5% em 5% (5% a 95%).',
               'const cortesMega = <double>[']
    linhas += ['  ' + ', '.join('%.3f' % x for x in qs[i:i + 10]) + ', //' for i in range(0, 19, 10)]
    linhas += ['];', '// TABELA-FIM']
    if dart is None:
        print('\n'.join(linhas))
        return
    with open(dart, encoding='utf-8') as f:
        t = f.read()
    a, resto = t.split('// TABELA-INICIO', 1)
    with open(dart, 'w', encoding='utf-8', newline='\n') as f:
        f.write(a + '\n'.join(linhas) + resto.split('// TABELA-FIM', 1)[1])
    print('tabela gravada em', dart)


if __name__ == '__main__':
    {'baixar': baixar, 'medir': medir}[sys.argv[1]](*sys.argv[2:])

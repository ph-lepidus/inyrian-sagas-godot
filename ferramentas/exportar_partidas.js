'use strict';
/* Joga no jogo web partidas inteiras entre os quatro povos, de dois ou três lados, todos pela IA, e guarda o que
   aconteceu em testes/partidas_web.json, para testes/comparar_partidas.gd conferir com a daqui.
   Sem névoa, que só interessa à tela.
   Uso: node ferramentas/exportar_partidas.js [pasta do jogo web] */
const fs = require('fs'), path = require('path'), { Worker, isMainThread, workerData, parentPort } = require('worker_threads');
const MINUTOS = 40, PARTIDAS = [[42, [0, 0]], [7, [1, 1]], [1234, [2, 2]], [5, [2, 0]], [99, [2, 1]], [31, [1, 0]], [64, [2, 2]], [88, [1, 1]], [17, [1, 2]], [23, [0, 1]],
  [42, [2, 2], 'ao'], [7, [2, 2], 'vh'], [1234, [1, 1], 'ov'], [5, [1, 1], 'ha'], [99, [2, 2], 'va'], [31, [2, 2], 'ho'], [64, [1, 1], 'aa'], [88, [0, 0], 'vo'], [17, [2, 2], 'oo'], [23, [1, 1], 'vv'],
  [42, [2, 2, 2], 'hao'], [7, [1, 1, 1], 'vha'], [1234, [2, 1, 1], 'ovh'], [5, [2, 2, 2], 'aov']];

function jogar(web, semente, niveis, povos) {
  const nada = () => { }, mudo = new Proxy({}, { get: () => nada }), doc = new Proxy(nada, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : doc, apply: () => doc });
  const jogo = ['engine.js', 'world.js', 'data.js', 'lang.js', 'sim.js', 'ai.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8').replace(/^'use strict';/, '')).join('\n');
  const tirar = (s, a) => { if (!s.includes(a)) throw new Error('o jogo web mudou: não achei ' + a); return s.replace(a, ''); };
  const codigo = tirar(jogo, 'if (G.tk % 4 === 0) vision();'); // a névoa só interessa à tela
  const X = new Function('FX', 'UI', 'window', 'document', codigo + '\n;return { mulb, newGame, step, rehash, supply, get G() { return G; } }')(mudo, mudo, {}, doc); // sem vm, que é bem mais lento
  X.newGame({ seed: semente, map: 0, players: niveis.map((diff, i) => ({ f: povos[i], ai: true, diff })) }); const G = X.G; G.exp.fill(1);
  Math.random = X.mulb(semente); X.rehash(); X.supply();
  const fotos = [], ondas = niveis.map(() => []), de = p => [...G.ents.values()].filter(e => e.o === p.i);
  while (G.tk < MINUTOS * 1200 && !G.over) {
    X.step(); for (const p of G.players) if (p.ai.wave > ondas[p.i].length) ondas[p.i].push(Math.round(G.t));
    if (G.tk % 200 === 0) fotos.push(G.players.map(p => { const E = de(p); return [p.g, p.w, p.su, p.sm, p.tier, p.up[0] + p.up[1] + p.up[2], E.reduce((n, e) => n + (e.lv || 0), 0), E.reduce((n, e) => n + (e.it || []).length, 0), E.filter(e => e.k === 'u').length, E.filter(e => e.k === 'b').length]; }));
  }
  return { semente, niveis, povos, bases: G.players.map(p => p.slot), segundos: Math.round(G.t), vencedor: G.over && G.players.filter(p => p.alive).length === 1 ? G.players.findIndex(p => p.alive) : -1, ondas, limpos: G.camps.filter(c => c.n <= 0).length, fotos };
}

if (isMainThread) {
  const web = path.resolve(process.argv[2] || path.join(__dirname, '../../inyrian-sagas'));
  Promise.all(PARTIDAS.map(([semente, niveis, povos = 'hh']) => new Promise((ok, erro) => new Worker(__filename, { workerData: { web, semente, niveis, povos } }).on('message', ok).on('error', erro)))).then(l => {
    fs.writeFileSync(path.join(__dirname, '../testes/partidas_web.json'), JSON.stringify(l));
    for (const p of l) console.log(`partida ${p.semente} (${p.povos}, ${p.niveis}): vence ${p.vencedor} em ${p.segundos} s, ondas em ${p.ondas.map(o => o.join(' ')).join(' | ')}`);
  });
} else parentPort.postMessage(jogar(workerData.web, workerData.semente, workerData.niveis, workerData.povos));

'use strict';
/* Joga no jogo web o começo de algumas partidas da IA e guarda, minuto a minuto, onde estão as
   tropas do primeiro lado, todas as construções e o que ele vê, em
   testes/nevoa_web.json, para testes/comparar_nevoa.gd
   conferir com a daqui.
   Uso: node ferramentas/exportar_nevoa.js [pasta do jogo web] */
const fs = require('fs'), path = require('path');
const web = path.resolve(process.argv[2] || path.join(__dirname, '../../inyrian-sagas'));
const nada = () => { }, mudo = new Proxy({}, { get: () => nada }), doc = new Proxy(nada, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : doc, apply: () => doc });
const codigo = ['engine.js', 'world.js', 'data.js', 'lang.js', 'sim.js', 'ai.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8').replace(/^'use strict';/, '')).join('\n');
const regra = 'if (o === G.me && !G.exp[Z * N + X]) return false;'; // quem joga aqui é a IA, que não depende da névoa
if (!codigo.includes(regra)) throw new Error('o jogo web mudou: não achei ' + regra);
const X = new Function('FX', 'UI', 'window', 'document', codigo.replace(regra, '') + '\n;return { mulb, newGame, step, rehash, supply, VIS, get G() { return G; } }')(mudo, mudo, {}, doc);
const linhas = v => { let s = ''; for (let i = 0; i < v.length; i += 4) s += (v[i] | v[i + 1] << 1 | v[i + 2] << 2 | v[i + 3] << 3).toString(16); return s; };
const partidas = [[42, 'hh'], [7, 'ao'], [1234, 'va']].map(([semente, povos]) => {
  X.newGame({ seed: semente, map: 0, players: [...povos].map(f => ({ f, ai: true, diff: 2 })) }); const G = X.G, fotos = [];
  Math.random = X.mulb(semente); X.rehash(); X.supply();
  const nome = e => e.k === 'b' ? 'b_' + e.t : e.t, cm = v => +v.toFixed(6);
  while (G.tk < 14400 && !G.over) { // 12 minutos: passa por uma noite e meia
    X.step(); if (G.tk % 1200 === 0) fotos.push({ tempo: G.t, vista: linhas(X.VIS), tropas: [...G.ents.values()].filter(e => e.k === 'u' ? e.o === 0 : e.k === 'b').map(e => [nome(e), e.o, cm(e.x), cm(e.z), e.k === 'b' && e.pg < 1 ? 0 : 1, e.seen ? 1 : 0]) });
  }
  console.log(semente, povos, fotos.map(f => f.tropas.length).join(' ')); return { semente, povos, fotos };
});
fs.writeFileSync(path.join(__dirname, '../testes/nevoa_web.json'), JSON.stringify(partidas));

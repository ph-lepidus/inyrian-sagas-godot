'use strict';
/* Traz do jogo web (repositório inyrian-sagas) o que a versão em Godot reaproveita:
   - modelos/*.glb: os modelos, que no jogo web são construídos por código;
   - dados/tropas.json: a ficha de cada tropa e a tabela de dano por tipo de armadura;
   - testes/lutas_web.json: lutas simuladas pelo jogo web, para comparar com a simulação em GDScript;
   - texturas/ruido.png: o ruído usado no chão e na água;
   - testes/mapas_web.json: resumo de mapas gerados pelo jogo web, para comparar com o gerador em GDScript.
   Uso: node ferramentas/exportar_do_jogo_web.js [pasta do jogo web] */
const fs = require('fs'), path = require('path'), vm = require('vm'), zlib = require('zlib'), crypto = require('crypto');
const web = path.resolve(process.argv[2] || path.join(__dirname, '../../inyrian-sagas')), raiz = path.join(__dirname, '..');
const fonte = ['engine.js', 'world.js', 'models.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8')).join('\n');
const { MODELS, STYLE, MB, genWorld } = vm.runInNewContext(fonte + '\n;({ MODELS, STYLE, MB, genWorld })', { console });

/* Só o que as etapas já usam. As outras facções entram quando chegar a vez delas. */
const quais = k => /^(h_|w_|l_|b_h_|b_mine$|tree|pr\d|rock$|p_(arrow|rock)$)/.test(k);

/* Cada vértice leva, além de posição e normal:
   COLOR_0 = cor (sRGB, como no jogo web) e, no alfa, o material / 3 (0 comum, 1 cor do time, 2 brilho, 3 metal);
   TEXCOORD_0 e TEXCOORD_1 = pivô (x, y, z) e número da parte animada, lidos por shaders/modelo.gdshader. */
function glb(nome) {
  const b = new MB(); MODELS[nome].fn(b);
  const vistos = new Map(), at = { POSITION: [], NORMAL: [], COLOR_0: [], TEXCOORD_0: [], TEXCOORD_1: [] }, ix = [];
  for (let i = 0; i < b.v.length; i += 14) {
    const v = b.v.slice(i, i + 14).map(Math.fround), ch = v.join();
    if (!vistos.has(ch)) {
      vistos.set(ch, vistos.size); const l = Math.hypot(v[3], v[4], v[5]) || 1;
      at.POSITION.push(v[0], v[1], v[2]); at.NORMAL.push(v[3] / l, v[4] / l, v[5] / l);
      at.COLOR_0.push(...v.slice(6, 9).map(c => Math.min(1, c)), v[9] / 3); at.TEXCOORD_0.push(v[10], v[11]); at.TEXCOORD_1.push(v[12], v[13]);
    }
    ix.push(vistos.get(ch));
  }
  const n = vistos.size, partes = [], views = [], acc = []; let pos = 0;
  const poe = (arr, alvo, extra) => { const u = Buffer.from(arr.buffer); partes.push(u); views.push({ buffer: 0, byteOffset: pos, byteLength: u.length, target: alvo }); acc.push({ bufferView: views.length - 1, ...extra }); pos += u.length; return acc.length - 1; };
  const attributes = {}; for (const k in at) {
    const c = at[k].length / n, e = { componentType: 5126, count: n, type: 'VEC' + c };
    if (k === 'POSITION') { const f = Math.fround; e.min = [0, 1, 2].map(j => at[k].reduce((m, x, i) => i % 3 === j ? Math.min(m, f(x)) : m, Infinity)); e.max = [0, 1, 2].map(j => at[k].reduce((m, x, i) => i % 3 === j ? Math.max(m, f(x)) : m, -Infinity)); }
    attributes[k] = poe(new Float32Array(at[k]), 34962, e);
  }
  const indices = poe(new Uint32Array(ix), 34963, { componentType: 5125, count: ix.length, type: 'SCALAR' });
  const g = { asset: { version: '2.0', generator: 'inyrian-sagas-godot' }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ name: nome, mesh: 0 }], meshes: [{ name: nome, primitives: [{ attributes, indices, material: 0 }] }], materials: [{ name: 'modelo', pbrMetallicRoughness: { metallicFactor: 0, roughnessFactor: 1 } }], buffers: [{ byteLength: pos }], bufferViews: views, accessors: acc };
  let j = Buffer.from(JSON.stringify(g)); j = Buffer.concat([j, Buffer.alloc((4 - j.length % 4) % 4, 32)]); const bin = Buffer.concat(partes);
  const cab = Buffer.alloc(20), cb = Buffer.alloc(8); cab.write('glTF'); cab.writeUInt32LE(2, 4); cab.writeUInt32LE(28 + j.length + bin.length, 8); cab.writeUInt32LE(j.length, 12); cab.write('JSON', 16); cb.writeUInt32LE(bin.length, 0); cb.write('BIN\0', 4);
  fs.writeFileSync(path.join(raiz, 'modelos', nome + '.glb'), Buffer.concat([cab, j, cb, bin])); return ix.length / 3;
}

function png(w, h, rgba) {
  const crc = b => { let c = ~0; for (const x of b) { c ^= x; for (let k = 0; k < 8; k++) c = c >>> 1 ^ (c & 1 ? 0xEDB88320 : 0); } return ~c >>> 0; };
  const bloco = (t, d) => { const o = Buffer.alloc(12 + d.length); o.writeUInt32BE(d.length, 0); o.write(t, 4); d.copy(o, 8); o.writeUInt32BE(crc(o.subarray(4, 8 + d.length)), 8 + d.length); return o; };
  const cab = Buffer.alloc(13); cab.writeUInt32BE(w, 0); cab.writeUInt32BE(h, 4); cab[8] = 8; cab[9] = 6;
  const linhas = Buffer.alloc(h * (w * 4 + 1)); for (let y = 0; y < h; y++) Buffer.from(rgba.buffer, y * w * 4, w * 4).copy(linhas, y * (w * 4 + 1) + 1);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), bloco('IHDR', cab), bloco('IDAT', zlib.deflateSync(linhas)), bloco('IEND', Buffer.alloc(0))]);
}
/* Mesmo ruído ladrilhável criado no construtor de Engine, em engine.js. */
function ruido() {
  const S = 256, d = new Uint8Array(S * S * 4), lerp = (a, b, t) => a + (b - a) * t, ss = x => x * x * (3 - 2 * x);
  const per = (f, sd) => { const g = new Float32Array(f * f); let s = sd; for (let i = 0; i < f * f; i++) { s = (s * 16807) % 2147483647; g[i] = s / 2147483647; } return (x, y) => { x *= f / S; y *= f / S; const X = x | 0, Y = y | 0, u = ss(x - X), v = ss(y - Y), G = (a, b) => g[(b % f) * f + a % f]; return lerp(lerp(G(X, Y), G(X + 1, Y), u), lerp(G(X, Y + 1), G(X + 1, Y + 1), u), v); }; };
  for (let c = 0; c < 4; c++) { const o = [8, 16, 32, 64, 128].map((f, i) => per(f, 991 * (c + 1) + i * 77 + 3)); for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) d[(y * S + x) * 4 + c] = Math.min(1, Math.max(0, (o[0](x, y) * .4 + o[1](x, y) * .25 + o[2](x, y) * .17 + o[3](x, y) * .11 + o[4](x, y) * .07 - .5) * 1.7 + .5)) * 255; }
  return png(S, S, d);
}

let tri = 0, qt = 0; for (const k of Object.keys(MODELS).filter(quais)) { tri += glb(k); qt++; }
fs.writeFileSync(path.join(raiz, 'texturas/ruido.png'), ruido());
const md5 = a => crypto.createHash('md5').update(Buffer.from(a.buffer, a.byteOffset, a.byteLength)).digest('hex');
const mapas = [1, 7, 42, 1234, 5150, 77777, 100000].map(seed => { const w = genWorld(seed, 0); return { semente: seed, bloqueio: md5(w.blk), arvores: md5(w.tree), alturas: Array.from({ length: 200 }, (_, i) => w.H[i * 83]), bases: w.bases, enfeites: w.props.length, enfeite0: w.props[0] }; });
fs.writeFileSync(path.join(raiz, 'testes/mapas_web.json'), JSON.stringify(mapas));
console.log(qt + ' modelos, ' + tri + ' triângulos, ' + mapas.length + ' mapas de referência');

/* ---- tropas e lutas de referência ---- */
const nada = () => { }, mudo = new Proxy({}, { get: () => nada });
const doc = new Proxy(nada, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : doc, apply: () => doc });
const jogo = ['engine.js', 'world.js', 'data.js', 'lang.js', 'sim.js', 'ai.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8').replace(/^'use strict';/, '')).join('\n');
const X = vm.runInNewContext(jogo + '\n;({ U, DMGT, Math, mulb, genWorld, newGame, addU, groupMove, give, step, ent, get G() { return G; }, get WD() { return WD; } })', { console, performance, FX: mudo, UI: mudo, window: {}, document: doc });
const doVarograd = t => /^(h|w|l)_/.test(t), tropas = {};
for (const t of Object.keys(X.U).filter(doVarograd)) {
  const u = X.U[t]; tropas[t] = { vida: u.hp, dano: u.d, tipo_dano: u.dt, recarga: u.cd, alcance: u.rg, alcance_min: u.mrg || 0, velocidade: u.sp, armadura: u.ar, tipo_armadura: u.ac, raio: u.r || .52, mana: u.mp || 0, projetil: u.pr || '', area: u.spl || 0, esquiva: u.ev || 0, trabalhador: u.role === 'w', maquina: !!u.mech, habilidade: (u.ab || [''])[0], estilo: STYLE[t] };
}
fs.mkdirSync(path.join(raiz, 'dados'), { recursive: true });
fs.writeFileSync(path.join(raiz, 'dados/tropas.json'), JSON.stringify({ tropas, dano_por_armadura: X.DMGT }, null, 1));

/* Cada luta: duas fileiras se atacam na clareira da primeira base do mapa 42. */
X.newGame({ seed: 42, map: 0, players: [{ f: 'h' }, { f: 'h' }] }); X.genWorld(42, 0); // de novo, para tirar as minas do caminho
function luta(semente, a, b, segundos) {
  const G = X.G; G.ents.clear(); G.tk = G.t = 0; G.nid = 1; G.cont = 1; G.items = []; G.camps = []; for (const p of G.players) p.alive = false;
  G.corpses = []; G.proj = []; G.zones = [];
  X.Math.random = X.mulb(semente); // o mesmo sorteio de GeradorMapa.Sorteio
  const [bx, bz] = X.WD.bases[0], fila = (l, o, z) => l.map((t, i) => X.addU(t, o, bx + (i - (l.length - 1) / 2) * 1.3, bz + z));
  const A = fila(a, 0, -5), B = fila(b, 1, 5); X.groupMove(A, 'amove', bx, bz + 5); X.groupMove(B, 'amove', bx, bz - 5);
  const fotos = []; for (let i = 1; i <= segundos * 20; i++) { X.step(); if (i % 20 === 0) fotos.push([...G.ents.values()].map(e => [e.id, e.x, e.z, e.hp])); }
  return { semente, a, b, fotos };
}
const n = (t, k) => Array(k).fill(t);
const lutas = [
  luta(1, ['h_druz'], ['h_druz'], 40), luta(2, ['h_vityaz'], ['h_archer', 'h_archer'], 30), luta(3, ['h_volkhv'], ['l_scout'], 30), luta(4, ['l_witch', 'h_druz'], ['w_axe', 'h_vedun'], 40), luta(5, ['h_porok'], n('h_druz', 3), 7), // depois disso o Porok recua contra o morro, e a busca de caminho desempata diferente
 
  luta(6, [...n('h_druz', 4), ...n('h_archer', 3)], [...n('w_axe', 3), ...n('w_gun', 3)], 45), luta(7, ['h_vityaz', 'h_vityaz', 'h_volkhv', 'h_vedun', 'l_scout'], ['h_druz', 'h_druz', 'h_druz', 'h_archer', 'l_witch'], 45)
];
/* E o placar de muitos sorteios da mesma luta, para quando os detalhes divergirem. */
const placar = (a, b, k) => { let v = 0, m = 0; for (let s = 0; s < k; s++) { const f = luta(100 + s, a, b, 60).fotos.at(-1), na = f.filter(e => e[0] <= a.length).length, nb = f.length - na; v += na > nb; m += na - nb; } return { a, b, partidas: k, vitorias_a: v, saldo_medio: m / k }; };
const placares = [[n('h_druz', 4), n('h_archer', 9)], [n('h_vityaz', 3), n('w_gun', 8)], [[...n('h_druz', 3), ...n('h_volkhv', 2), 'h_vedun'], [...n('w_axe', 3), ...n('h_archer', 4)]], [n('l_scout', 5), [...n('h_druz', 3), 'l_witch']]].map(([a, b]) => placar(a, b, 24));
fs.writeFileSync(path.join(raiz, 'testes/lutas_web.json'), JSON.stringify({ lutas, placares }));
console.log(Object.keys(tropas).length + ' tropas; placares: ' + placares.map(p => `${p.vitorias_a}/${p.partidas} (${p.saldo_medio.toFixed(2)})`).join(', '));

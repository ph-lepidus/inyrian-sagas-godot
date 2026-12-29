'use strict';
/* Traz do jogo web (repositório inyrian-sagas) o que a versão em Godot reaproveita:
   - modelos/*.glb: os modelos, que no jogo web são construídos por código;
   - dados/tropas.json: a ficha de cada tropa e a tabela de dano por tipo de armadura;
   - dados/construcoes.json: a ficha de cada construção e o preço dos níveis e das melhorias;
   - dados/habilidades.json: as habilidades dos heróis e a experiência que cada nível pede;
   - dados/itens.json: os itens dos heróis, as criaturas de cada acampamento e o que elas deixam cair;
   - icones/*.svg: os desenhos dos botões;
   - testes/lutas_web.json: lutas simuladas pelo jogo web, para comparar com a simulação em GDScript;
   - testes/economia_web.json: quatro minutos de coleta, obras e treino, para comparar do mesmo jeito;
   - texturas/ruido.png: o ruído usado no chão e na água;
   - testes/mapas_web.json: resumo de mapas gerados pelo jogo web, para comparar com o gerador em GDScript.
   Uso: node ferramentas/exportar_do_jogo_web.js [pasta do jogo web] [--sem-lutas] */
const fs = require('fs'), path = require('path'), vm = require('vm'), zlib = require('zlib'), crypto = require('crypto');
const web = path.resolve(process.argv.slice(2).find(a => !a.startsWith('--')) || path.join(__dirname, '../../inyrian-sagas')), raiz = path.join(__dirname, '..');
const fonte = ['engine.js', 'world.js', 'models.js', 'velachia.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8')).join('\n');
const { MODELS, STYLE, MB, genWorld } = vm.runInNewContext(fonte + '\n;({ MODELS, STYLE, MB, genWorld })', { console });

/* O machado de arremesso não é usado por ninguém. */
const quais = k => k !== 'p_axe';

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

// Os modelos refeitos em low poly vêm de converter_modelos.mjs: não voltar aos antigos.
const refeitos = JSON.parse(fs.readFileSync(path.join(__dirname, 'modelos.json'), 'utf8'));
let tri = 0, qt = 0; for (const k of Object.keys(MODELS).filter(quais).filter(k => !refeitos[k])) { tri += glb(k); qt++; }
fs.writeFileSync(path.join(raiz, 'texturas/ruido.png'), ruido());
const md5 = a => crypto.createHash('md5').update(Buffer.from(a.buffer, a.byteOffset, a.byteLength)).digest('hex');
const mapas = [1, 7, 42, 1234, 5150, 77777, 100000].map(seed => { const w = genWorld(seed, 0); return { semente: seed, bloqueio: md5(w.blk), arvores: md5(w.tree), alturas: Array.from({ length: 200 }, (_, i) => w.H[i * 83]), bases: w.bases, enfeites: w.props.length, enfeite0: w.props[0] }; });
fs.writeFileSync(path.join(raiz, 'testes/mapas_web.json'), JSON.stringify(mapas));
console.log(qt + ' modelos, ' + tri + ' triângulos, ' + mapas.length + ' mapas de referência');

/* ---- tropas e lutas de referência ---- */
const nada = () => { }, mudo = new Proxy({}, { get: () => nada });
const doc = new Proxy(nada, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : doc, apply: () => doc });
const jogo = ['engine.js', 'world.js', 'data.js', 'lang.js', 'sim.js', 'ai.js'].map(f => fs.readFileSync(path.join(web, f), 'utf8').replace(/^'use strict';/, '')).join('\n');
const X = new Function('FX', 'UI', 'window', 'document', jogo + '\n;return { U, B, BKEYS, FKEYS, HX, gainXP, learn, TIERC, UPC, UPS, AB, IT, giveItem, useItem, freeNear,  DROPS, CAMPS, NEU, DMGT, cell, addB, train, canPlace, supply, rehash, mulb, genWorld, newGame, addU, groupMove, give, step, ent, get G() { return G; }, get WD() { return WD; } }')(mudo, mudo, {}, doc); // sem vm, que é bem mais lento
const tropas = {}, so = o => Object.fromEntries(Object.entries(o).filter(([, v]) => v)); // "so" tira o que é zero ou falso
for (const t of Object.keys(X.U).filter(quais)) {
  const u = X.U[t]; tropas[t] = { povo: u.f, vida: u.hp, dano: u.d, tipo_dano: u.dt, recarga: u.cd, alcance: u.rg, alcance_min: u.mrg || 0, velocidade: u.sp, armadura: u.ar, tipo_armadura: u.ac, raio: u.r || .52, mana: u.mp || 0, projetil: u.pr || '', area: u.spl || 0, esquiva: u.ev || 0, trabalhador: u.role === 'w', maquina: !!u.mech, habilidade: u.hero ? '' : (u.ab || [''])[0], estilo: STYLE[t], cabeca: MODELS[t].head, ouro: u.g || 0, madeira: u.w || 0, suprimento: u.s, tempo: u.bt || 0, nivel: u.ti || 1,
    ...so({ voa: !!u.fly, invocada: !!u.sm, polvora: !!u.gp, furia: !!u.bers, regenera: u.rgn, roubo_de_vida: u.ls, saque: u.loot, atordoa: u.bash, nivel_de_criatura: u.lv, heroi: !!u.hero, habilidades: u.hero && u.ab }) };
}
fs.mkdirSync(path.join(raiz, 'dados'), { recursive: true });
fs.writeFileSync(path.join(raiz, 'dados/tropas.json'), JSON.stringify({ tropas, dano_por_armadura: X.DMGT }, null, 1));

/* Habilidades dos heróis. O efeito de cada uma está em scripts/sim/herois.gd; aqui vão os números. */
const MODO = { unit: 'alvo', point: 'ponto', none: 'propria', aura: 'aura' }, USO = { enemy: 'inimigo', around: 'em_volta', around2: 'em_volta', fight: 'luta', allies: 'aliados', aoe: 'area', flee: 'fuga' };
const EFEITO = { dmg: 'dano', rdmg: 'dano_de_tiro', mdmg: 'dano_magico', rng: 'alcance', arm: 'armadura', haste: 'veloz', life: 'vampiro', regen: 'vida', mregen: 'mana' }, habilidades = {};
for (const k of new Set(Object.values(X.U).flatMap(u => u.hero ? u.ab : []))) {
  const a = X.AB[k]; habilidades[k] = { modo: MODO[a.k], ...so({ mana: a.mp, recarga: a.cd, alcance: a.rg, raio: a.rad, suprema: !!a.ult, valores: a.v, uso: USO[a.ai], aura: a.b && [a.b, a.b2].filter(b => b).map(([t, v]) => [EFEITO[t], v]) }) };
}
fs.writeFileSync(path.join(raiz, 'dados/habilidades.json'), JSON.stringify({ habilidades, experiencia: X.HX }, null, 1));

/* Itens. O que os de usar fazem está em funções: aqui, cada um é usado por um herói e um aliado para medir a cura e a mana. */
X.newGame({ seed: 42, map: 0, players: [{ f: 'h' }] });
const itens = {};
for (const k in X.IT) {
  const i = X.IT[k], s = i.s || {}, [bx, bz] = X.WD.bases[0], dois = [0, 1].map(d => Object.assign(X.addU('H_radomir', 0, bx + d * 2, bz), { hp: 1, mhp: 1e4, mp: 0, mmp: 1e4 })); X.rehash(); if (i.use) i.fx(dois[0]);
  const [cura, alheia] = dois.map(u => u.hp - 1); for (const u of dois) X.G.ents.delete(u.id);
  itens[k] = so({ cargas: i.use && i.ch, cura, cura_em_volta: !!alheia, da_mana: dois[0].mp, dano: s.d, armadura: s.ar, vida: s.hp, mana: s.mp, regenera_mana: s.mr, velocidade: s.sp });
}
fs.writeFileSync(path.join(raiz, 'dados/itens.json'), JSON.stringify({ itens, quedas: X.DROPS, acampamentos: X.CAMPS }, null, 1));

const construcoes = {};
for (const f of X.FKEYS) for (const k of X.BKEYS) {
  const b = X.B[f + '_' + k]; construcoes[`b_${f}_${k}`] = { povo: f, papel: k, lado: b.sz, vida: b.hp, armadura: b.ar, tipo_armadura: b.ac, ouro: b.g, madeira: b.w, tempo: b.bt, suprimento: b.sup || 0, nivel: b.ti || 1, requer: (b.req || []).map(r => `b_${f}_${r}`), treina: b.tr, visao: b.sight, dano: b.d || [0, 0], tipo_dano: b.dt || '', recarga: b.cd || 0, alcance: b.rg || 0, projetil: b.pr || '' };
}
const preco = c => ({ ouro: c.g, madeira: c.w, tempo: c.bt });
fs.writeFileSync(path.join(raiz, 'dados/construcoes.json'), JSON.stringify({ construcoes, niveis: X.TIERC.slice(2).map(preco), forja: X.UPC.map(preco), propria: preco(X.UPS) }, null, 1));

/* ---- ícones dos botões, desenhados em 64 x 64 ---- */
const ui = fs.readFileSync(path.join(web, 'ui.js'), 'utf8'), GL = vm.runInNewContext('(' + ui.match(/const GL = (\{[\s\S]*?\n\});/)[1] + ')');
const [CC, U2IC] = ['CC', 'U2IC'].map(n => vm.runInNewContext('(' + ui.match(new RegExp('const ' + n + ' = (\\{.*\\});'))[1] + ')'));
const svg = d => `<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">${d}</svg>\n`;
const desenho = ([g, a, b]) => {
  const flocos = Array.from({ length: 6 }, (_, i) => `<path transform="rotate(${i * 60})" d="M0 0V-26M0-16L-8-23M0-16L8-23"/>`).join('');
  const glifo = g === 'flake' ? `<g transform="translate(32 32) scale(.8)" stroke="${a}" stroke-width="4.5" stroke-linecap="round" fill="none">${flocos}</g>` : `<path transform="translate(6.4 6.4) scale(.8)" fill="url(#g)" fill-rule="evenodd" stroke="#000000" stroke-opacity=".5" stroke-width="1.5" d="${GL[g]}"/>`;
  return svg(`<defs><radialGradient id="f" gradientUnits="userSpaceOnUse" cx="32" cy="26" r="44"><stop offset="0" stop-color="${b}"/><stop offset="1" stop-color="#07050a"/></radialGradient><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="0" y1="4" x2="0" y2="60"><stop offset="0" stop-color="#ffffff"/><stop offset=".35" stop-color="${a}"/><stop offset="1" stop-color="${a}"/></linearGradient></defs><rect width="64" height="64" fill="url(#f)"/>${glifo}`);
};
fs.mkdirSync(path.join(raiz, 'icones'), { recursive: true });
const icones = { atacar: CC.atk, parar: CC.stop, manter: CC.hold, patrulhar: CC.pat, construir: CC.build, reparar: CC.rep, cancelar: CC.x, voltar: CC.back, aprender: CC.learn, nivel: CC.tier, melhoria0: CC.u0, melhoria1: CC.u1, ...Object.fromEntries(X.FKEYS.map(f => ['melhoria2_' + f, U2IC[f]])) };
for (const u of Object.values(tropas)) if (u.habilidade) icones[u.habilidade] = X.AB[u.habilidade].ic;
for (const k in habilidades) icones[k] = X.AB[k].ic;
for (const k in itens) icones['item_' + k] = X.IT[k].ic;
for (const k in icones) fs.writeFileSync(path.join(raiz, 'icones', k + '.svg'), desenho(icones[k]));
for (const [k, g, c] of [['ouro', 'gold', '#ffd75a'], ['madeira', 'wood', '#a8d070'], ['suprimento', 'food', '#e8d8b8']]) fs.writeFileSync(path.join(raiz, 'icones', k + '.svg'), svg(`<path fill="${c}" fill-rule="evenodd" d="${GL[g]}"/>`));

/* ---- economia de referência: um jogador, sem inimigos, com ordens em horas marcadas ---- */
function economia(semente) {
  X.newGame({ seed: semente, map: 0, players: [{ f: 'h' }] }); const G = X.G, p = G.players[0]; G.cont = 1; G.exp.fill(1);
  for (const e of [...G.ents.values()]) if (e.camp !== undefined) G.ents.delete(e.id); G.camps = [];
  const E = [...G.ents.values()], casa = E.find(e => e.k === 'b'), trab = E.filter(e => e.k === 'u'), mina = X.ent(trab[0].ord.id); Math.random = X.mulb(semente); X.rehash();
  const cabe = []; for (let z = 2; z < 126; z += 3) for (let x = 2; x < 126; x += 3) cabe.push(+X.canPlace('h_house', x + .5, z + .5, 0), +X.canPlace('h_barr', x, z, 0));
  const lugar = t => { const m = X.B[t].sz % 2 ? .5 : 0; for (let r = 7; r < 20; r++) for (let i = 0; i < 24; i++) { const a = i / 24 * Math.PI * 2, x = Math.floor(casa.x + Math.cos(a) * r) + m, z = Math.floor(casa.z + Math.sin(a) * r) + m; if (X.canPlace(t, x, z, 0) && Math.hypot(x - mina.x, z - mina.z) > 7) return [x, z]; } };
  const obras = [], fotos = [], acha = t => [...G.ents.values()].find(e => e.t === t), ergue = (t, us) => { const [x, z] = lugar(t); obras.push({ t: G.tk, tipo: 'b_' + t, x, z, quem: us.map(u => trab.indexOf(u)) }); us.forEach(u => X.give(u, { t: 'build', b: t, x, z })); };
  const treina = (em, k, t) => { const b = acha(em); X.train(b, k, t); obras.push({ t: G.tk, em: 'b_' + em, k, o_que: t }); };
  const agenda = { 0: () => { casa.rl = { x: mina.x, z: mina.z, id: mina.id }; treina('h_hall', 'u', 'h_worker'); treina('h_hall', 'u', 'h_worker'); }, 100: () => ergue('h_house', [trab[4]]), 900: () => ergue('h_barr', [trab[4]]), 2000: () => treina('h_barr', 'u', 'h_druz'), 2100: () => treina('h_barr', 'u', 'h_archer'), 2800: () => ergue('h_forge', [trab[3]]), 3900: () => treina('h_forge', 'up', 0), 4000: () => treina('h_hall', 'tier') };
  for (let i = 0; i < 6000; i++) { if (agenda[i]) agenda[i](); X.step(); if (G.tk % 200 === 0) fotos.push([p.g, p.w, p.su, p.sm, p.tier, p.up[0], [...G.ents.values()].filter(e => e.k === 'u').length, [...G.ents.values()].filter(e => e.k === 'b' && e.pg >= 1).length, mina.gold]); }
  return { semente, base: p.slot, cabe: cabe.join(''), trabalhadores: 5, obras, fotos };
}
const economias = [42, 7, 1234].map(economia);
fs.writeFileSync(path.join(raiz, 'testes/economia_web.json'), JSON.stringify(economias));
for (const e of economias) console.log(`economia ${e.semente}: ` + e.fotos.at(-1).join(' ') + ' | ' + e.obras.map(o => o.tipo || o.o_que).join(' '));
if (process.argv.includes('--sem-lutas')) process.exit(); // as lutas levam mais de um minuto

/* Cada luta: duas fileiras se atacam na clareira da primeira base do mapa 42. */
X.newGame({ seed: 42, map: 0, players: [{ f: 'h' }, { f: 'h' }] }); X.genWorld(42, 0); // de novo, para tirar as minas do caminho
/* Os heróis entram no nível 6, com a suprema, e a cada segundo usam a primeira habilidade que puderem no inimigo mais antigo. */
function preparar_heroi(u) { X.gainXP(u, X.HX[5]); for (const i of [0, 1, 2, 0, 1, 3]) X.learn(u, X.U[u.t].ab[i]); u.mp = u.mmp; }
function usar_habilidade(u) {
  const t = [...X.G.ents.values()].find(e => e.o !== u.o), k = X.U[u.t].ab.find(k => X.AB[k].k !== 'aura' && u.mp >= X.AB[k].mp && !(u.acd[k] > X.G.t)); if (!t || !k || u.ord && u.ord.t === 'cast') return;
  const volta = { t: 'amove', x: t.x, z: t.z }; X.give(u, X.AB[k].k === 'unit' ? { t: 'cast', k, id: t.id } : { t: 'cast', k, x: X.AB[k].k === 'none' ? u.x : t.x, z: X.AB[k].k === 'none' ? u.z : t.z }); u.qu = [volta];
}
/* Com melhoria, os dois lados têm a que é própria do povo. Com acampamento, as criaturas ficam no lugar do lado b, e os heróis levam os itens. */
function luta(semente, a, b, segundos, melhoria = 0, acampamento = -1, itens = []) {
  const povo = l => l.length ? X.U[l[0]].f : 'h'; [a, b].forEach((l, i) => { X.G.players[i].f = povo(l); X.G.players[i].up = [0, 0, melhoria]; });
  const G = X.G; G.ents.clear(); G.tk = G.t = 0; G.nid = 1; G.cont = 1; G.items = []; G.camps = []; G.players[0].g = 0; for (const p of G.players) p.alive = false;
  G.corpses = []; G.proj = []; G.zones = [];
  Math.random = X.mulb(semente); // o mesmo sorteio de GeradorMapa.Sorteio
  const [bx, bz] = X.WD.bases[0], fila = (l, o, z) => l.map((t, i) => X.addU(t, o, bx + (i - (l.length - 1) / 2) * 1.3, bz + z));
  const A = fila(a, 0, -5), B = fila(b, 1, 5); for (const u of [...A, ...B]) if (u.lv) { preparar_heroi(u); for (const k of itens) X.giveItem(u, { k, ch: X.IT[k].ch }); }
  if (acampamento >= 0) {
    const l = X.CAMPS[acampamento]; G.camps = [{ x: bx, z: bz + 5, ty: acampamento, n: l.length }];
    l.forEach((t, i) => { const an = i / l.length * Math.PI * 2, r = acampamento > 2 ? 3.6 : 3.2, q = X.freeNear(bx + Math.cos(an) * r, bz + 5 + Math.sin(an) * r), u = X.addU(t, X.NEU, q[0], q[1]); u.camp = 0; u.hx = q[0]; u.hz = q[1]; u.yaw = Math.PI / 2 - an; });
  }
  X.groupMove(A, 'amove', bx, bz + 5); X.groupMove(B, 'amove', bx, bz - 5);
  const fotos = []; for (let i = 1; i <= segundos * 20; i++) { X.step(); if (i % 20 === 0) for (const u of [...G.ents.values()]) if (u.lv) usar_habilidade(u);
    if (i % 20 === 0) fotos.push([...G.ents.values()].map(e => [e.id, e.x, e.z, e.hp])); }
  return { semente, a, b, melhoria, acampamento, itens, caiu: G.items.map(i => i.k), ouro: G.players[0].g, xp: A.map(u => u.xp || 0), fotos };
}
const n = (t, k) => Array(k).fill(t);
const lutas = [
  luta(1, ['h_druz'], ['h_druz'], 40), luta(2, ['h_vityaz'], ['h_archer', 'h_archer'], 30), luta(3, ['h_volkhv'], ['l_scout'], 30), luta(4, ['l_witch', 'h_druz'], ['w_axe', 'h_vedun'], 40), luta(5, ['h_porok'], n('h_druz', 3), 7), // depois disso o Porok recua contra o morro, e a busca de caminho desempata diferente
  luta(6, [...n('h_druz', 4), ...n('h_archer', 3)], [...n('w_axe', 3), ...n('w_gun', 3)], 45), luta(7, ['h_vityaz', 'h_vityaz', 'h_volkhv', 'h_vedun', 'l_scout'], ['h_druz', 'h_druz', 'h_druz', 'h_archer', 'l_witch'], 45),
  // o que Varograd não tem: voo, corrente, roubo de vida, saque, esqueletos, fúria, regeneração, atordoamento, demônios, frenesi, pólvora e fogo alquímico
  luta(8, ['a_serpe', 'a_blade'], ['h_archer', 'h_druz', 'h_druz'], 40), luta(9, ['a_mage', 'a_blade', 'a_elk'], n('o_grunt', 3), 40), luta(10, ['n_knight', 'g_raider', 'g_raider'], ['v_pike', 'v_duel', 'v_strad'], 40),
  luta(11, ['n_necro', 'a_blade', 'a_blade', 'a_priest'], n('h_druz', 4), 40), luta(12, ['o_berserk', 't_spear', 't_healer'], ['n_knight', 'a_archer', 'a_archer'], 40), luta(13, ['y_war'], n('h_druz', 5), 40),
  luta(14, ['o_warlock', 'o_shaman', 'o_grunt'], ['v_guard', 'v_strel'], 40), luta(15, ['o_warlock', 'o_boar'], ['v_alch', 'v_pike', 'v_surg'], 40, 1), luta(16, n('a_archer', 3), n('v_strel', 3), 30, 1),
  luta(17, ['v_carab', 'v_gren', 'v_organ'], [...n('g_raider', 5), 'a_serpe'], 14, 1), /* no aperto, o arredondamento das duas linguagens passa a contar */ luta(18, ['y_hill', 'o_grunt'], ['a_elk', 'g_bomber', 'a_blade'], 20), luta(19, ['v_cannon', 'v_pike', 'v_pike'], ['o_cata', 'o_grunt', 'o_grunt'], 20),
  luta(20, ['H_radomir'], n('o_grunt', 4), 40), luta(21, ['H_miroslava'], n('o_grunt', 4), 40), luta(22, ['H_grukh'], n('h_druz', 5), 40), luta(23, ['H_zharka'], n('h_druz', 4), 40),
  luta(24, ['H_naevys', 'a_archer'], n('v_pike', 4), 40), luta(25, ['H_ildrath', 'a_mage'], n('v_pike', 5), 40), luta(26, ['H_ludmila', 'v_strad'], n('a_blade', 4), 40), luta(27, ['H_dmitar', 'v_strel'], n('a_blade', 4), 40),
  luta(28, ['H_radomir', 'H_miroslava', 'h_druz', 'h_archer', 'h_vedun'], ['H_grukh', 'H_zharka', 'o_grunt', 'o_shaman', 't_spear'], 40), luta(29, ['H_naevys', 'H_ildrath', 'a_blade', 'a_archer', 'a_serpe'], ['H_ludmila', 'H_dmitar', 'v_pike', 'v_strel', 'v_alch'], 40),
  // acampamentos de criaturas neutras, com itens que mudam dano, armadura, vida, mana e velocidade
  luta(30, n('h_druz', 3), [], 40, 0, 0), luta(31, ['H_radomir'], [], 40, 0, 1, ['claws', 'ring']), luta(32, ['H_naevys', 'a_archer', 'a_blade'], [], 40, 0, 2, ['amulet', 'boots']),
  luta(33, ['H_grukh', 'o_grunt', 'o_warlock'], [], 40, 0, 3, ['heart']), luta(34, ['H_ludmila', 'H_dmitar', ...n('v_pike', 3), 'v_alch'], [], 40, 0, 4, ['crown', 'boots']), luta(35, ['h_druz'], [], 40, 0, 3)
];
/* E o placar de muitos sorteios da mesma luta, para quando os detalhes divergirem. */
const placar = (a, b, k, melhoria = 0) => { let v = 0, m = 0; for (let s = 0; s < k; s++) { const f = luta(100 + s, a, b, 60, melhoria).fotos.at(-1), na = f.filter(e => X.ent(e[0]).o === 0).length, nb = f.length - na; v += na > nb; m += na - nb; } return { a, b, melhoria, partidas: k, vitorias_a: v, saldo_medio: m / k }; };
const placares = [[n('h_druz', 4), n('h_archer', 9)], [n('h_vityaz', 3), n('w_gun', 8)], [[...n('h_druz', 3), ...n('h_volkhv', 2), 'h_vedun'], [...n('w_axe', 3), ...n('h_archer', 4)]], [n('l_scout', 5), [...n('h_druz', 3), 'l_witch']],
  [['a_serpe', ...n('a_archer', 4), ...n('a_blade', 3), 'a_mage', 'a_priest'], [...n('o_grunt', 4), 'o_berserk', 'o_warlock', 'o_shaman', 't_spear', 't_spear'], 1], [['n_knight', 'n_necro', 'n_necro', ...n('g_raider', 5), 'a_elk'], [...n('v_pike', 5), ...n('v_strel', 4), 'v_surg'], 1],
  [['y_war', ...n('t_spear', 3), 'o_boar', 't_healer'], ['v_guard', 'v_carab', 'v_gren', 'v_alch', 'v_duel', 'v_organ', 'v_strad'], 1], [[...n('v_pike', 4), ...n('v_strel', 4), 'v_alch'], [...n('h_druz', 4), ...n('h_archer', 4), 'h_volkhv'], 1],
  [['H_radomir', 'H_miroslava', ...n('h_druz', 4), ...n('h_archer', 4)], ['H_grukh', 'H_zharka', ...n('o_grunt', 4), ...n('t_spear', 3)]], [['H_naevys', 'H_ildrath', ...n('a_blade', 4), ...n('a_archer', 4)], ['H_ludmila', 'H_dmitar', ...n('v_pike', 5), ...n('v_strel', 4)]]].map(([a, b, m]) => placar(a, b, 24, m));
fs.writeFileSync(path.join(raiz, 'testes/lutas_web.json'), JSON.stringify({ lutas, placares }));
console.log(Object.keys(tropas).length + ' tropas; placares: ' + placares.map(p => `${p.vitorias_a}/${p.partidas} (${p.saldo_medio.toFixed(2)})`).join(', '));

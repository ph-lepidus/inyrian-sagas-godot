// Leva os modelos feitos no NoctAssetForge3D (glb com ossos, clipes e textura pintada) ao formato do jogo.
// A ferramenta em si não faz parte deste repositório; aqui só entram os modelos gerados.
// Uso: node ferramentas/converter_modelos.mjs pasta-dos-glb [nome,nome...]
// A lista de modelos, com a escala de cada um, está em ferramentas/modelos.json.
//
// Para cada modelo saem, em modelos/:
//   nome.glb          malha única. UV = textura; COLOR = osso 1, osso 2, peso do osso 2.
//   nome_cor.png      a pintura; a parte na cor do time vem em cinza claro.
//   nome_mascara.png  vermelho = cor do time, verde = brilha sozinho, azul = metal.
//   nome.ossos        poses prontas, uma matriz 3x4 por osso e quadro, em meia precisão: o shader só as lê.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const RAIZ = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const [, , origem, quais] = process.argv;
const LISTA = JSON.parse(fs.readFileSync(path.join(RAIZ, 'ferramentas/modelos.json'), 'utf8'));
const CLIPES = ['idle', 'walk', 'attack'];
const QUADROS = { idle: 16, walk: 16, attack: 24 };

const vezes = (a, b) => { // matrizes 4x4 em colunas
  const r = new Array(16).fill(0);
  for (let c = 0; c < 4; c++) for (let l = 0; l < 4; l++) for (let k = 0; k < 4; k++) r[c * 4 + l] += a[k * 4 + l] * b[c * 4 + k];
  return r;
};
const matriz = ([x, y, z], [a, b, c, w], [sx, sy, sz]) => [
  (1 - 2 * (b * b + c * c)) * sx, 2 * (a * b + c * w) * sx, 2 * (a * c - b * w) * sx, 0,
  2 * (a * b - c * w) * sy, (1 - 2 * (a * a + c * c)) * sy, 2 * (b * c + a * w) * sy, 0,
  2 * (a * c + b * w) * sz, 2 * (b * c - a * w) * sz, (1 - 2 * (a * a + b * b)) * sz, 0, x, y, z, 1];
const no = (m, [x, y, z], w) => [0, 1, 2].map((l) => m[l] * x + m[4 + l] * y + m[8 + l] * z + m[12 + l] * w);
const unitario = (v) => { const n = Math.hypot(...v) || 1; return v.map((x) => x / n); };
const meia = new Float32Array(1), bits = new Uint32Array(meia.buffer);
function meiaPrecisao(v) {
  meia[0] = v;
  const f = bits[0], s = (f >>> 16) & 0x8000, e = ((f >>> 23) & 255) - 112, m = f & 0x7fffff;
  if (e <= 0) return e < -10 ? s : s | ((m | 0x800000) >> (14 - e));
  return s | ((e << 10) + ((m + 0x1000) >> 13)); // o arredondamento pode subir o expoente, e tudo bem
}

function ler(arquivo) {
  const b = fs.readFileSync(arquivo), n = b.readUInt32LE(12), j = JSON.parse(b.subarray(20, 20 + n)), bin = b.subarray(28 + n);
  const N = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };
  const T = { 5121: ['readUInt8', 1, 255], 5123: ['readUInt16LE', 2, 65535], 5125: ['readUInt32LE', 4, 1], 5126: ['readFloatLE', 4, 1], 5120: ['readInt8', 1, 127], 5122: ['readInt16LE', 2, 32767] };
  const dados = (i) => {
    const a = j.accessors[i], v = j.bufferViews[a.bufferView], [f, t, k] = T[a.componentType], c = N[a.type];
    const passo = v.byteStride || t * c, o = (v.byteOffset || 0) + (a.byteOffset || 0);
    return Array.from({ length: a.count }, (_, q) => Array.from({ length: c }, (_, p) => bin[f](o + q * passo + p * t) / (a.normalized ? k : 1)));
  };
  const imagem = (i) => { const v = j.bufferViews[j.images[i].bufferView]; return bin.subarray(v.byteOffset || 0, (v.byteOffset || 0) + v.byteLength); };
  return { j, dados, imagem };
}

function amostrar(tempos, valores, modo, t, giro) {
  let i = tempos.findIndex(([x]) => x > t) - 1;
  if (i === -2) i = tempos.length - 1;
  const v = (q) => (modo === 'CUBICSPLINE' ? valores[q * 3 + 1] : valores[q]);
  if (i < 0) return v(0);
  if (i >= tempos.length - 1 || modo === 'STEP') return v(i);
  const [t0, t1] = [tempos[i][0], tempos[i + 1][0]], u = (t - t0) / (t1 - t0), [a, b] = [v(i), v(i + 1)];
  let r;
  if (modo === 'CUBICSPLINE') {
    const [sa, eb, d] = [valores[i * 3 + 2], valores[(i + 1) * 3], t1 - t0], [u2, u3] = [u * u, u * u * u];
    r = a.map((_, k) => (2 * u3 - 3 * u2 + 1) * a[k] + d * (u3 - 2 * u2 + u) * sa[k] + (3 * u2 - 2 * u3) * b[k] + d * (u3 - u2) * eb[k]);
  } else {
    const s = giro && a.reduce((q, x, k) => q + x * b[k], 0) < 0 ? -1 : 1;
    r = a.map((x, k) => x + (b[k] * s - x) * u);
  }
  return giro ? unitario(r) : r;
}

function converter(nome, { de = nome.toLowerCase(), escala = 1 }) {
  const { j, dados, imagem } = ler(path.join(origem, `${de}.glb`));
  const pai = new Array(j.nodes.length).fill(-1);
  j.nodes.forEach((n, i) => (n.children || []).forEach((c) => { pai[c] = i; }));
  const mundo = (poses) => {
    const m = [];
    const de = (i) => (m[i] ??= (() => {
      const n = { ...j.nodes[i], ...poses[i] }, l = n.matrix || matriz(n.translation || [0, 0, 0], n.rotation || [0, 0, 0, 1], n.scale || [1, 1, 1]);
      return pai[i] < 0 ? l : vezes(de(pai[i]), l);
    })());
    j.nodes.forEach((_, i) => de(i));
    return m;
  };
  const repouso = mundo({});
  const V = { pos: [], nor: [], uv: [], cor: [] }, indices = [], pele = j.skins?.[0];
  const usados = new Map(); // junta da pele -> osso do jogo: só entram os que movem algum vértice
  const osso = (q) => { if (!usados.has(q)) usados.set(q, usados.size); return usados.get(q); };
  j.nodes.forEach((n, i) => {
    if (n.mesh === undefined) return;
    for (const p of j.meshes[n.mesh].primitives) {
      const A = p.attributes, base = V.pos.length;
      const comPele = n.skin !== undefined && A.JOINTS_0 !== undefined;
      const M = comPele ? null : repouso[i];
      const [P, N, U] = [dados(A.POSITION), dados(A.NORMAL), dados(A.TEXCOORD_0)];
      const [J, W] = comPele ? [dados(A.JOINTS_0), dados(A.WEIGHTS_0)] : [];
      P.forEach((v, k) => {
        V.pos.push((M ? no(M, v, 1) : v).map((x) => x * escala));
        V.nor.push(unitario(M ? no(M, N[k], 0) : N[k]));
        V.uv.push(U[k]);
        if (!comPele) return V.cor.push([0, 0, 0, 255]);
        const o = W[k].map((w, q) => [w, J[k][q]]).sort((a, b) => b[0] - a[0]); // bastam os dois mais fortes
        const [[w0, a], [w1, b]] = o, peso = w1 / (w0 + w1);
        V.cor.push([osso(a), peso > 0.01 ? osso(b) : osso(a), Math.round(peso * 255), 255]);
      });
      for (const [q] of dados(p.indices)) indices.push(base + q);
    }
  });

  // poses: uma linha de texels por linha de matriz, uma coluna por quadro
  let faixas = null;
  if (usados.size) {
    const inv = dados(pele.inverseBindMatrices), linhas = [], ordem = [...usados.keys()];
    faixas = [];
    for (const c of CLIPES) {
      const a = (j.animations || []).find((x) => x.name === c), n = a ? QUADROS[c] : 1;
      const canais = a ? a.channels.map((ch) => { const s = a.samplers[ch.sampler]; return { no: ch.target.node, oque: ch.target.path, t: dados(s.input), v: dados(s.output), modo: s.interpolation }; }) : [];
      const fim = Math.max(0, ...canais.map((k) => k.t[k.t.length - 1][0]));
      faixas.push([linhas.length, n]);
      for (let q = 0; q < n + 1; q++) { // o último repete o fim do clipe, para a volta não dar salto
        const poses = {};
        for (const k of canais) (poses[k.no] ??= {})[k.oque] = amostrar(k.t, k.v, k.modo, (fim * q) / n, k.oque === 'rotation');
        const m = mundo(poses);
        linhas.push(ordem.map((o) => { const r = vezes(m[pele.joints[o]], inv[o]); r[12] *= escala; r[13] *= escala; r[14] *= escala; return r; }));
      }
    }
    const [L, A] = [linhas.length, ordem.length * 3], b = Buffer.alloc(24 + L * A * 8);
    [L, A, ...faixas.flatMap(([i, n]) => [i | (n << 16)])].forEach((x, i) => b.writeUInt32LE(x, i * 4));
    linhas.forEach((ossos, x) => ossos.forEach((m, o) => { for (let l = 0; l < 3; l++) for (let c = 0; c < 4; c++) b.writeUInt16LE(meiaPrecisao(m[c * 4 + l]), 24 + ((o * 3 + l) * L + x) * 8 + c * 2); }));
    fs.writeFileSync(path.join(RAIZ, 'modelos', `${nome}.ossos`), b);
  }

  gravarGlb(nome, V, indices);
  const variante = (v) => { // a pintura de sempre ou a máscara, que vem como variante de material
    const lista = j.extensions?.KHR_materials_variants?.variants?.map((x) => x.name) ?? [], i = lista.findIndex((x) => x.endsWith(v));
    const p = j.meshes.flatMap((m) => m.primitives)[0], m = i < 0 ? p.material : p.extensions.KHR_materials_variants.mappings.find((x) => x.variants.includes(i)).material;
    return imagem(j.textures[j.materials[m].pbrMetallicRoughness.baseColorTexture.index].source);
  };
  fs.writeFileSync(path.join(RAIZ, 'modelos', `${nome}_cor.png`), variante('/cor'));
  fs.writeFileSync(path.join(RAIZ, 'modelos', `${nome}_mascara.png`), variante('/mascara'));
  for (const t of ['cor', 'mascara']) importar(`${nome}_${t}.png`);
  const [x0, x1] = [Math.min(...V.pos.map((p) => p[1])), Math.max(...V.pos.map((p) => p[1]))];
  console.log(`${nome}: ${indices.length / 3} triângulos, ${usados.size} ossos, altura ${x0.toFixed(2)} a ${x1.toFixed(2)}`);
}

function gravarGlb(nome, V, indices) {
  const n = V.pos.length, partes = [
    Buffer.from(new Float32Array(V.pos.flat()).buffer), Buffer.from(new Float32Array(V.nor.flat()).buffer),
    Buffer.from(new Float32Array(V.uv.flat()).buffer), Buffer.from(new Uint8Array(V.cor.flat())), Buffer.from(new Uint32Array(indices).buffer)];
  let o = 0;
  const bufferViews = partes.map((p, i) => { const v = { buffer: 0, byteOffset: o, byteLength: p.length, target: i === 4 ? 34963 : 34962 }; o += p.length; return v; });
  const lim = (f) => [0, 1, 2].map((k) => V.pos.reduce((a, p) => f(a, p[k]), V.pos[0][k])).map(Math.fround);
  const j = {
    asset: { version: '2.0', generator: 'Inyrian Sagas' }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name: nome }],
    meshes: [{ name: nome, primitives: [{ attributes: { POSITION: 0, NORMAL: 1, TEXCOORD_0: 2, COLOR_0: 3 }, indices: 4 }] }],
    accessors: [
      { bufferView: 0, componentType: 5126, count: n, type: 'VEC3', min: lim(Math.min), max: lim(Math.max) }, { bufferView: 1, componentType: 5126, count: n, type: 'VEC3' },
      { bufferView: 2, componentType: 5126, count: n, type: 'VEC2' }, { bufferView: 3, componentType: 5121, normalized: true, count: n, type: 'VEC4' },
      { bufferView: 4, componentType: 5125, count: indices.length, type: 'SCALAR' }],
    bufferViews, buffers: [{ byteLength: o }],
  };
  let t = Buffer.from(JSON.stringify(j)); t = Buffer.concat([t, Buffer.alloc((4 - (t.length % 4)) % 4, 32)]);
  const cab = (tam, tipo) => { const b = Buffer.alloc(8); b.writeUInt32LE(tam, 0); b.writeUInt32LE(tipo, 4); return b; };
  const corpo = Buffer.concat([cab(t.length, 0x4e4f534a), t, cab(o, 0x4e4942), ...partes]), h = Buffer.alloc(12);
  h.write('glTF', 0); h.writeUInt32LE(2, 4); h.writeUInt32LE(12 + corpo.length, 8);
  fs.writeFileSync(path.join(RAIZ, 'modelos', `${nome}.glb`), Buffer.concat([h, corpo]));
}

/** Textura sem perda e com mipmaps; o Godot completa o resto quando importa. */
function importar(arquivo) {
  const f = path.join(RAIZ, 'modelos', `${arquivo}.import`);
  if (!fs.existsSync(f)) fs.writeFileSync(f, '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n');
}

for (const [nome, o] of Object.entries(LISTA)) if (!quais || quais.split(',').includes(nome)) converter(nome, o);

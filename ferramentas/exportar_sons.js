// Grava os sons e a música do jogo web em arquivos: os efeitos em sons/*.wav e, por povo, a música
// em sons/musica_*.ogg e os dois tambores da luta em sons/tambor*_*.wav. O próprio audio.js faz o
// som, dentro de um contexto de áudio que grava em vez de tocar.
// Uso: node ferramentas/exportar_sons.js /caminho/do/jogo-web
// Precisa do Playwright com o Chromium e do ffmpeg.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const web = process.argv[2], saida = path.join(__dirname, '..', 'sons');
const TAXA = 44100, CICLOS = 6; // cada ciclo tem 64 tempos, os quatro acordes do povo
const EFEITOS = [...fs.readFileSync(path.join(web, 'audio.js'), 'utf8').matchAll(/case '(\w+)'/g)].map(m => m[1]);

/* Dentro da página: devolve os canais gravados, em Float32 e base64. */
async function gravar({ o, povo, taxa, ciclos }) {
  let s = 7; for (const c of o + povo) s = s * 31 + c.charCodeAt(0) | 0;
  const sorte = () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  Math.random = sorte;
  const BT = { h: .36, a: .42, o: .33, v: .3 }[povo], musica = o === 'musica', tambor = o.startsWith('tambor');
  const volta = musica ? Math.round(ciclos * 64 * BT * taxa) : tambor ? Math.round(8 * BT * taxa) : 0;
  const c = new OfflineAudioContext(povo ? 2 : 1, volta ? volta + 4 * taxa : 2 * taxa, taxa);
  let agora = 0;
  Object.defineProperty(c, 'currentTime', { get: () => agora }); Object.defineProperty(c, 'state', { get: () => 'running' });
  window.AudioContext = function () { return c; };
  Object.assign(SND, { c: null, vol: 1, mus: 1, last: {}, mel: 0 }); SND.init();
  // O limitador da saída junta efeitos e música, então fica para o jogo.
  SND.sg.disconnect(); SND.sg.connect(c.destination); SND.mg.disconnect(); SND.mg.connect(c.destination);
  if (musica) {
    window.MENU = { f: povo }; const bater = SND.drum; SND.drum = () => { }; SND.nt = 0;
    const fim = volta / taxa - .8 - BT / 2; for (let t = 0; t < fim; t += .5) { agora = t; SND.music(); } agora = fim; SND.music(); // aos poucos, como no jogo: ele pula o que ficou para trás
    if (SND.bar !== ciclos * 64) throw new Error('compassos demais ou de menos: ' + SND.bar); agora = 0; SND.drum = bater;
  } else if (tambor) {
    if (o === 'tambor1') { SND.drum(0, .16, true); SND.drum(3 * BT, .16, false); } else { SND.drum(2 * BT, .16, false); SND.drum(6 * BT, .16, false); }
  } else { let n = 0; Math.random = () => n++ ? sorte() : .5; SND.last[o] = -9; SND.play(o); }
  const b = await c.startRendering(), l = [];
  for (let k = 0; k < b.numberOfChannels; k++) {
    let d = b.getChannelData(k);
    if (volta) { const r = d.slice(0, volta); for (let i = volta; i < d.length; i++) r[(i - volta) % volta] += d[i]; d = r; } // o que ainda soa no fim passa para o começo
    else { let f = d.length; while (f > 1 && Math.abs(d[f - 1]) < 2e-4) f--; d = d.slice(0, f); }
    const u = new Uint8Array(d.buffer); let t = ''; for (let i = 0; i < u.length; i += 32768) t += String.fromCharCode(...u.subarray(i, i + 32768)); l.push(btoa(t));
  }
  return l;
}

/* A música é baixinha: gravada quatro vezes mais alta, perde menos; Sons.GANHO_DA_MUSICA desfaz. */
function wav(canais, taxa, ganho) {
  const n = canais[0].length, k = canais.length, b = Buffer.alloc(44 + n * k * 2); let pico = 0;
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * k * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(k, 22); b.writeUInt32LE(taxa, 24); b.writeUInt32LE(taxa * k * 2, 28); b.writeUInt16LE(k * 2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * k * 2, 40);
  for (let i = 0; i < n; i++) for (let c = 0; c < k; c++) { const v = canais[c][i] * ganho; pico = Math.max(pico, Math.abs(v)); b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + (i * k + c) * 2); }
  if (pico > 1) console.log('  estourou:', pico);
  return [b, pico];
}

(async () => {
  const nav = await chromium.launch();
  const um = async (o, povo = '') => {
    const p = await nav.newPage(); await p.setContent('<p></p>'); await p.addScriptTag({ content: 'const clamp = (v, a, b) => Math.max(a, Math.min(b, v));' + fs.readFileSync(path.join(web, 'audio.js'), 'utf8') + ';window.SND = SND;' });
    const canais = (await p.evaluate(gravar, { o, povo, taxa: TAXA, ciclos: CICLOS })).map(t => { const b = Buffer.from(t, 'base64'); return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); });
    await p.close(); const [b, pico] = wav(canais, TAXA, povo ? 4 : 1), nome = path.join(saida, o + (povo && '_' + povo));
    if (o === 'musica') execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'wav', '-i', 'pipe:0', '-c:a', 'libvorbis', '-q:a', '3', '-bitexact', nome + '.ogg'], { input: b, maxBuffer: 1e9 }); else fs.writeFileSync(nome + '.wav', b);
    console.log((o + ' ' + povo).padEnd(12), (canais[0].length / TAXA).toFixed(2) + ' s', 'pico', pico.toFixed(2));
  };
  for (const e of EFEITOS) await um(e);
  await Promise.all([...'haov'].flatMap(f => ['musica', 'tambor1', 'tambor2'].map(o => um(o, f))));
  await nav.close();
})();

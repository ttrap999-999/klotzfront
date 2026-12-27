/** Eigene Musik: wird im Browser berechnet, ist also garantiert lizenzfrei und braucht keine Dateien. */
export type Stueck = { id: string; name: string; stimmung: string }
type Bau = Stueck & { bpm: number; grund: number; akkorde: number[][]; melodie: (number | null)[]; schlag: string; bass: OscillatorType; klang: OscillatorType }

const STUECKE: Bau[] = [
  { id: 'wuselschritt', name: 'Wuselschritt', stimmung: 'flott, verspielt', bpm: 132, grund: 60, schlag: 'x.h.s.h.x.x.s.hh', bass: 'square', klang: 'triangle',
    akkorde: [[0, 4, 7], [9, 12, 16], [5, 9, 12], [7, 11, 14]], melodie: [12, null, 16, 12, 19, null, 16, null, 14, null, 17, 14, 21, null, 19, null] },
  { id: 'huepfkasten', name: 'Hüpfkasten', stimmung: 'tanzbar', bpm: 120, grund: 57, schlag: 'x.h.x.h.x.h.x.hs', bass: 'sawtooth', klang: 'square',
    akkorde: [[0, 3, 7], [8, 12, 15], [3, 7, 10], [10, 14, 17]], melodie: [12, null, null, 15, null, null, 19, null, 17, null, null, 15, null, 10, null, null] },
  { id: 'laternenlicht', name: 'Laternenlicht', stimmung: 'ruhig, nachts', bpm: 84, grund: 53, schlag: 'x..h..s.x.xh..s.', bass: 'sine', klang: 'triangle',
    akkorde: [[0, 3, 7, 10], [5, 8, 12, 15], [3, 7, 10, 14], [7, 10, 14, 17]], melodie: [null, 15, null, null, 14, null, 10, null, null, null, 12, null, null, 7, null, null] },
  { id: 'tiefsee', name: 'Tiefsee', stimmung: 'entspannt', bpm: 72, grund: 55, schlag: '................', bass: 'sine', klang: 'sine',
    akkorde: [[0, 7, 11, 14], [5, 9, 12, 16], [9, 12, 16, 19], [7, 12, 14, 19]], melodie: [19, null, null, null, 23, null, null, null, null, null, 26, null, null, null, 21, null] },
  { id: 'sternenstaub', name: 'Sternenstaub', stimmung: 'weit, treibend', bpm: 108, grund: 50, schlag: 'x...s..xx...s.h.', bass: 'sawtooth', klang: 'triangle',
    akkorde: [[0, 7, 12, 15], [8, 12, 15, 20], [3, 10, 15, 19], [10, 14, 17, 22]], melodie: [24, 19, 15, 19, 24, 19, 15, 19, 22, 19, 15, 19, 27, 19, 15, 19] },
]
export const MUSIK: Stueck[] = STUECKE.map(({ id, name, stimmung }) => ({ id, name, stimmung }))

const hz = (note: number) => 440 * 2 ** ((note - 69) / 12)

/** Berechnet eine nahtlos wiederholbare Schleife von vier Takten. */
export async function baueMusik(id: string): Promise<AudioBuffer> {
  const s = STUECKE.find((x) => x.id === id)!
  const sech = 60 / s.bpm / 4
  const laenge = sech * 64
  const ctx = new OfflineAudioContext(2, Math.round(laenge * 44100), 44100)
  const master = ctx.createDynamicsCompressor()
  const aus = ctx.createGain()
  aus.gain.value = 0.8
  master.connect(aus).connect(ctx.destination)

  const ton = (note: number, t: number, dauer: number, laut: number, form: OscillatorType, filter = 6000, pan = 0) => {
    const o = ctx.createOscillator(), g = ctx.createGain(), f = ctx.createBiquadFilter(), p = ctx.createStereoPanner()
    o.type = form
    o.frequency.value = hz(note)
    f.frequency.value = filter
    p.pan.value = pan
    const ende = Math.min(t + dauer, laenge)
    g.gain.setValueAtTime(0, t)
    g.gain.linearRampToValueAtTime(laut, t + Math.min(0.02 + dauer * 0.1, dauer / 3))
    g.gain.exponentialRampToValueAtTime(0.0005, ende)
    o.connect(f).connect(g).connect(p).connect(master)
    o.start(t)
    o.stop(ende)
  }
  const rauschen = ctx.createBuffer(1, 44100 * 0.3, 44100)
  const d = rauschen.getChannelData(0)
  let saat = 7
  for (let i = 0; i < d.length; i++) d[i] = ((saat = (saat * 16807) % 2147483647) / 1073741823.5 - 1) * (1 - i / d.length) ** 2
  const zisch = (t: number, laut: number, dauer: number, ab: number) => {
    const b = ctx.createBufferSource(), f = ctx.createBiquadFilter(), g = ctx.createGain()
    b.buffer = rauschen
    f.type = 'highpass'
    f.frequency.value = ab
    g.gain.setValueAtTime(laut, t)
    g.gain.exponentialRampToValueAtTime(0.001, t + dauer)
    b.connect(f).connect(g).connect(master)
    b.start(t, 0, dauer)
  }

  for (let takt = 0; takt < 4; takt++) {
    const akk = s.akkorde[takt]
    const t0 = takt * 16 * sech
    akk.forEach((n, i) => ton(s.grund + n, t0, sech * 16, 0.07, 'triangle', 1800, (i / (akk.length - 1) - 0.5) * 0.8))
    for (let i = 0; i < 16; i++) {
      const t = t0 + i * sech
      const schlag = s.schlag[i]
      if (schlag === 'x') {
        const o = ctx.createOscillator(), g = ctx.createGain()
        o.frequency.setValueAtTime(140, t)
        o.frequency.exponentialRampToValueAtTime(42, t + 0.12)
        g.gain.setValueAtTime(0.6, t)
        g.gain.exponentialRampToValueAtTime(0.001, t + 0.25)
        o.connect(g).connect(master)
        o.start(t)
        o.stop(Math.min(t + 0.26, laenge))
      }
      if (schlag === 's') zisch(t, 0.35, 0.18, 1200)
      if (schlag === 'h') zisch(t, 0.13, 0.05, 7000)
      if (i % 4 === 0 || i === 6) ton(s.grund - 24 + akk[0] % 12, t, sech * 3, 0.26, s.bass, 420)
      const m = s.melodie[i]
      if (m !== null) ton(s.grund + m, t, sech * 3.5, 0.09, s.klang, 3200, i % 2 ? 0.35 : -0.35)
    }
  }
  return ctx.startRendering()
}

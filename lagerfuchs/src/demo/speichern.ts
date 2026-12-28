interface Downloads { save(r: { filename: string; data: string | Blob }): Promise<unknown> }
type Fenster = { claude?: { use?: (n: string) => Promise<Downloads | null> } };
// Gleich beim Start anfragen, damit beim Klick keine Wartezeit entsteht
let bereit: Promise<Downloads | null> | undefined;
export const bereiteSpeichernVor = () => (bereit ??= (globalThis as Fenster).claude?.use?.('downloads').catch(() => null) ?? Promise.resolve(null));

export async function speichereInVorschau(filename: string, data: string | Blob) {
  const nichts = new Error('Dateien lassen sich hier nicht speichern. In der fertigen App geht es.');
  const d = await Promise.race([bereiteSpeichernVor(), new Promise<null>((ok) => setTimeout(() => ok(null), 3000))]);
  if (!d) throw nichts;
  try { await d.save({ filename, data }); } catch (e) {
    const code = (e as { code?: string }).code;
    if (code === 'declined') return;
    throw code === 'rate_limited' ? new Error('Bitte kurz warten und noch einmal versuchen.') : nichts;
  }
}

import type { jsPDF } from 'jspdf';

export interface Etikett { code: string; titel: string; zeile: string }
export interface Bogen { id: string; name: string; seite: [number, number]; spalten: number; zeilen: number; b: number; h: number; links: number; oben: number; dx: number; dy: number }
// Maße in Millimetern
export const BOEGEN: Bogen[] = [
  { id: '70x37', name: 'A4 · 24 Etiketten (70 × 37 mm)', seite: [210, 297], spalten: 3, zeilen: 8, b: 70, h: 37, links: 0, oben: 0.5, dx: 70, dy: 37 },
  { id: '63x38', name: 'A4 · 21 Etiketten (63,5 × 38,1 mm)', seite: [210, 297], spalten: 3, zeilen: 7, b: 63.5, h: 38.1, links: 7.25, oben: 15.15, dx: 66, dy: 38.1 },
  { id: '48x25', name: 'A4 · 40 Etiketten (48,5 × 25,4 mm)', seite: [210, 297], spalten: 4, zeilen: 10, b: 48.5, h: 25.4, links: 8, oben: 21.5, dx: 48.5, dy: 25.4 },
  { id: '105x74', name: 'A4 · 8 große Etiketten (105 × 74 mm)', seite: [210, 297], spalten: 2, zeilen: 4, b: 105, h: 74, links: 0, oben: 0.5, dx: 105, dy: 74 },
  { id: '62x29', name: 'Etikettendrucker · 62 × 29 mm', seite: [62, 29], spalten: 1, zeilen: 1, b: 62, h: 29, links: 0, oben: 0, dx: 0, dy: 0 },
  { id: '57x32', name: 'Etikettendrucker · 57 × 32 mm', seite: [57, 32], spalten: 1, zeilen: 1, b: 57, h: 32, links: 0, oben: 0, dx: 0, dy: 0 },
];

/** Die PDF-Standardschrift kennt nur westeuropäische Zeichen. */
export const druckbar = (s: string) => [...s.replace(/›/g, '/').replace(/[–—−]/g, '-').replace(/[„“”]/g, '"').replace(/[‚‘’]/g, "'").replace(/[łŁ]/g, (c) => (c === 'ł' ? 'l' : 'L'))]
  .map((c) => (c.charCodeAt(0) < 256 && c.length === 1 ? c : (c.normalize('NFD')[0].charCodeAt(0) < 256 ? c.normalize('NFD')[0] : '?'))).join('');

function zeilen(pdf: jsPDF, s: string, breite: number, max: number): string[] {
  const alle = pdf.splitTextToSize(druckbar(s), breite) as string[];
  if (alle.length <= max) return alle;
  let letzte = alle[max - 1];
  while (letzte && pdf.getTextWidth(`${letzte}...`) > breite) letzte = letzte.slice(0, -1);
  return [...alle.slice(0, max - 1), `${letzte}...`];
}

export async function etikettenPdf(etiketten: Etikett[], bogen: Bogen, start = 0): Promise<Blob> {
  const [{ jsPDF }, { default: QRCode }] = await Promise.all([import('jspdf'), import('qrcode')]);
  const pdf = new jsPDF({ unit: 'mm', format: bogen.seite, orientation: bogen.seite[0] > bogen.seite[1] ? 'landscape' : 'portrait' });
  const proSeite = bogen.spalten * bogen.zeilen;
  etiketten.forEach((e, i) => {
    const pos = i + start;
    if (i && pos % proSeite === 0) pdf.addPage(bogen.seite, bogen.seite[0] > bogen.seite[1] ? 'landscape' : 'portrait');
    const x = bogen.links + ((pos % proSeite) % bogen.spalten) * bogen.dx;
    const y = bogen.oben + Math.floor((pos % proSeite) / bogen.spalten) * bogen.dy;
    const rand = Math.min(5, bogen.h * 0.1);
    const qr = Math.min(bogen.h - 2 * rand, bogen.b * 0.4);
    const oben = y + (bogen.h - qr) / 2;
    // QR als Vektor zeichnen: auf jedem Drucker gestochen scharf
    const m = QRCode.create(e.code, { errorCorrectionLevel: 'M' }).modules;
    const p = qr / m.size;
    pdf.setFillColor(0, 0, 0);
    for (let r = 0; r < m.size; r++)
      for (let c = 0; c < m.size; c++) {
        if (!m.get(r, c)) continue;
        let n = 1;
        while (c + n < m.size && m.get(r, c + n)) n++;
        pdf.rect(x + rand + c * p, oben + r * p, n * p, p + 0.02, 'F');
        c += n;
      }
    const tx = x + rand + qr + 3;
    const breite = bogen.b - (tx - x) - rand;
    const gross = Math.min(16, Math.max(8, bogen.h * 0.32));
    pdf.setFont('helvetica', 'bold').setFontSize(gross);
    const titel = zeilen(pdf, e.titel, breite, 3);
    const lh = gross * 0.3528 * 1.15;
    const klein = gross * 0.72;
    pdf.setFont('helvetica', 'normal').setFontSize(klein);
    const unten = e.zeile ? zeilen(pdf, e.zeile, breite, 2) : [];
    const hoehe = titel.length * lh + unten.length * klein * 0.42 + 1;
    let ty = y + (bogen.h - hoehe) / 2 + gross * 0.28;
    pdf.setFont('helvetica', 'bold').setFontSize(gross);
    for (const t of titel) { pdf.text(t, tx, ty); ty += lh; }
    pdf.setFont('helvetica', 'normal').setFontSize(klein);
    ty += 0.5;
    for (const t of unten) { pdf.text(t, tx, ty); ty += klein * 0.42; }
  });
  return pdf.output('blob');
}

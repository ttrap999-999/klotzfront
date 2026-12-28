import { useLiveQuery } from 'dexie-react-hooks';
import { Plus } from 'lucide-react';
import { Link } from 'react-router-dom';
import { BuchungZeile } from '../components/Buchungen';
import { Kopf, knopf, useBreit } from '../components/ui';
import { db } from '../lib/db';
import { useEinstellungen } from '../lib/einstellungen';
import { tageBis, zahl, zustand } from '../lib/format';
import { DemoHinweis } from '../demo/teile';
import { istDemo } from '../lib/supabase';
import { useLager } from '../lib/kontext';
import { ArtikelBrowser } from './ArtikelListe';

export function Uebersicht() {
  const { lager, artikel, darf, inventuren } = useLager();
  const pc = useBreit();
  const { ablaufTage } = useEinstellungen();
  const letzte = useLiveQuery(() => db().buchungen.where('[lager_id+zeitpunkt]').between([lager.id, ''], [lager.id, '\uffff']).reverse().limit(6).toArray(), [lager.id]);
  const rest = artikel.filter((a) => a.ablauf && a.bestand > 0).map((a) => tageBis(a.ablauf!));
  const offen = inventuren.find((i) => i.status === 'offen');
  const kacheln = [
    { name: 'Artikel', n: artikel.length, zu: '/artikel', farbe: '' },
    { name: 'Unter Mindestbestand', n: artikel.filter((a) => zustand(a) !== 'ok').length, zu: '/artikel?nur=knapp', farbe: 'text-gelb' },
    { name: `Läuft in ${ablaufTage} Tagen ab`, n: rest.filter((t) => t >= 0 && t <= ablaufTage).length, zu: '/artikel?nur=ablauf', farbe: 'text-gelb' },
    { name: 'Abgelaufen', n: rest.filter((t) => t < 0).length, zu: '/artikel?nur=abgelaufen', farbe: 'text-rot' },
  ];
  return (
    <>
      <Kopf titel="Übersicht">{darf && <Link to="/artikel/neu" className={knopf()}><Plus size={20} /> Neuer Artikel</Link>}</Kopf>
      {istDemo && <DemoHinweis />}
      {offen && <Link to={`/inventur/${offen.id}`} className="mb-4 flex min-h-12 items-center rounded-xl bg-tinte px-4 font-semibold text-grund">Inventur „{offen.name}“ läuft – weiterzählen</Link>}
      <ul className="mb-6 grid grid-cols-2 gap-2 lg:grid-cols-4 lg:gap-4">
        {kacheln.map((k) => (
          <li key={k.name}><Link to={k.zu} className="karte block h-full hover:bg-tief"><span className={`zahl block text-4xl leading-none ${k.n ? k.farbe : ''}`}>{zahl(k.n)}</span><span className="mt-1 block font-medium">{k.name}</span></Link></li>
        ))}
      </ul>
      {artikel.length && !pc ? (
          <section>
            <div className="mb-2 flex items-baseline justify-between"><h2 className="text-2xl">Zuletzt gebucht</h2><Link to="/verlauf" className="py-2 font-semibold underline underline-offset-4">Ganzer Verlauf</Link></div>
            <ul className="space-y-2">{letzte?.map((b) => <BuchungZeile key={b.id} b={b} />)}</ul>
            {letzte?.length === 0 && <p className="text-leise">Noch keine Buchungen.</p>}
          </section>
      ) : <ArtikelBrowser />}
    </>
  );
}

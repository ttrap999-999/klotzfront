# Wuselo

Kurzvideo-App als installierbare Web-App (PWA). Next.js, TypeScript, Tailwind CSS, Supabase. Ohne E-Mail und Passwort.

## Zwei Betriebsarten

| | Gerätemodus | Online-Modus |
|---|---|---|
| Einrichtung | keine | Supabase-Projekt, zwei Werte eintragen |
| Wo liegen die Daten? | nur im Browser auf dem Gerät | in deinem Supabase-Projekt |
| Andere Leute sehen dich | nein | ja |
| Inhalte zum Start | sechs selbst erzeugte Demo-Clips, vier Demo-Profile | leer |

Sind `NEXT_PUBLIC_SUPABASE_URL` und `NEXT_PUBLIC_SUPABASE_KEY` gesetzt, läuft der Online-Modus, sonst der Gerätemodus.

## Veröffentlichen, Schritt für Schritt (geht am Handy)

### Teil 1: App ins Netz bringen

1. Den Branch mit dem Ordner `wuselo` auf GitHub in `main` übernehmen.
2. Auf [vercel.com](https://vercel.com) mit GitHub anmelden, **Add New → Project** wählen und dieses Repository importieren.
3. Bei **Root Directory** auf **Edit** tippen und `wuselo` wählen. Das ist wichtig, sonst findet Vercel die App nicht.
4. **Deploy** tippen. Nach etwa einer Minute bekommst du eine Adresse mit `.vercel.app`.
5. Adresse am Handy öffnen und installieren. Android: in Wuselo unter **Einstellungen → Wuselo installieren**. iPhone: in Safari **Teilen → Zum Home-Bildschirm**.

Jetzt läuft Wuselo im Gerätemodus.

### Teil 2: Online-Modus mit Supabase

1. Auf [supabase.com](https://supabase.com) ein neues Projekt anlegen. Als Region **Frankfurt** nehmen.
2. **SQL Editor** öffnen, den Inhalt von `supabase/migrations/20261227000000_wuselo.sql` einfügen, **Run** tippen. Das legt Tabellen, Zugriffsregeln, Videospeicher und Echtzeit an. Nur einmal ausführen.
3. Unter **Authentication → Sign In / Providers** den Schalter **Allow anonymous sign-ins** einschalten.
4. In den Projekteinstellungen unter **API Keys** den *Publishable key* kopieren, dazu die Projekt-URL (`https://….supabase.co`).
5. In Vercel unter **Settings → Environment Variables** eintragen:
   - `NEXT_PUBLIC_SUPABASE_URL`: die Projekt-URL
   - `NEXT_PUBLIC_SUPABASE_KEY`: der Publishable key
6. Dort auch die Angaben fürs Impressum eintragen: `NEXT_PUBLIC_BETREIBER_NAME`, `…_STRASSE`, `…_ORT`, `…_EMAIL` und freiwillig `…_TELEFON`.
7. In Vercel unter **Deployments** beim neuesten Eintrag **Redeploy** wählen. Erst dann gelten die Werte.
8. Wuselo öffnen, Profil anlegen und dich im SQL Editor zum Admin machen (deinen Nutzernamen einsetzen):

   ```sql
   update public.profiles set is_admin = true where username = 'dein_name';
   ```

   App neu laden: Im Profil erscheint oben das Schild für den Adminbereich.

**Schlüssel:** Der Publishable key darf im Browser stehen, die Zugriffsregeln schützen die Daten. Den *Secret key* (`service_role`) braucht Wuselo nicht. Trag ihn nirgends ein.

### Bevor Fremde mitmachen

- Impressum und Datenschutz sind Vorlagen und keine Rechtsberatung. Lass sie prüfen, besonders wegen der Minderjährigen. Bist du selbst minderjährig, müssen deine Eltern als Betreiber auftreten.
- Mit Supabase und Vercel einen Vertrag zur Auftragsverarbeitung abschließen (in beiden Dashboards verfügbar).
- Meldungen im Adminbereich regelmäßig prüfen.
- Gegen massenhafte Fake-Profile hilft das Limit für anonyme Anmeldungen unter **Authentication → Rate Limits**.

## Gut zu wissen

- **Keine Anmeldung:** Das Profil hängt am Browser. Wer die Browserdaten löscht, verliert den Zugang. E-Mail-Login lässt sich später auf dieselben Supabase-Nutzer aufsetzen.
- **Alter:** ab 13, unter 16 mit Bestätigung der Eltern, unter 18 startet das Konto privat. Es ist eine Selbstauskunft, kein Altersnachweis.
- **Videobearbeitung** läuft auf dem Handy. Weggeschnittene Teile werden nie hochgeladen.
- **Musik** entsteht per Code im Browser (`src/lib/musik.ts`) und ist frei nutzbar.
- **Adminbereich im Gerätemodus:** Das erste Profil auf dem Gerät ist Admin.

## Entwickeln und testen

```bash
npm install
cp .env.example .env.local   # leer lassen für den Gerätemodus
npm run dev                  # http://localhost:3000
npm run build && npm start   # fertige Fassung mit Service Worker

node tests/geraet.e2e.mjs                               # Gerätemodus durchklicken
URL=… DB_URL=… node tests/online.e2e.mjs                # zwei Handys gegen Supabase
SUPABASE_URL=… SUPABASE_KEY=… DB_URL=… node --test tests/rls.test.mjs   # Zugriffsregeln
```

Die Tests brauchen Chromium (Pfad in `CHROME`), `ffmpeg` und `psql`. Online-Tests nur gegen ein Testprojekt laufen lassen.

| Ordner | Inhalt |
|---|---|
| `src/app` | Seiten |
| `src/components` | Feed, Kamera, Editor, Dialoge, Symbole |
| `src/lib` | Datenzugriff, Empfehlungen (`empfehlung.ts`), Videoberechnung (`media.ts`) |
| `supabase/migrations` | Datenbank mit allen Zugriffsregeln |

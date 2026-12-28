# Lagerfuchs – Anleitung

Du brauchst drei Dinge, in dieser Reihenfolge:

1. **Supabase** – speichert Konten, Bestände und Fotos (kostenlos)
2. **Webseite** – läuft auf Handy und PC im Browser (kostenlos)
3. **Apps** – für Android und iPhone (erst wenn die Webseite läuft)

Nach Schritt 1 und 2 ist Lagerfuchs voll benutzbar. Die Apps kannst du später bauen.

---

## 1. Supabase einrichten (ca. 10 Minuten)

1. Öffne **supabase.com**, melde dich an und klicke auf **New project**.
   - Name: `Lagerfuchs`, Region: **Central EU (Frankfurt)**
   - Lass dir ein Datenbank-Passwort erzeugen und bewahre es auf.
2. Warte, bis das Projekt fertig ist. Öffne links den **SQL Editor**.
3. Öffne auf GitHub die Datei `lagerfuchs/supabase/migrations/20260101000000_lagerfuchs.sql`, kopiere **alles**, füge es im SQL Editor ein und klicke auf **Run**.
   Es muss „Success“ erscheinen. Bitte nur einmal ausführen. Damit sind Tabellen, Zugriffsregeln, Fotospeicher und Echtzeit fertig.
4. Öffne **Project Settings › API Keys** und notiere:
   - die **Projekt-Adresse** (`https://….supabase.co`, steht unter „Data API“ oder oben bei **Connect**)
   - den **Publishable key** (`sb_publishable_…`)

> Der *Publishable key* darf öffentlich sein, die Zugriffsregeln schützen deine Daten.
> Den **Secret key** (`sb_secret_…`) darfst du **niemals** irgendwo eintragen oder weitergeben.

### E-Mails: bitte eine Variante wählen

Supabase verschickt ohne eigene Einrichtung E-Mails nur an Mitglieder deines Supabase-Teams. Andere bekommen keine.

- **Schnellstart:** **Authentication › Sign In / Providers › Email** und **Confirm email** ausschalten. Neue Konten funktionieren dann sofort. „Passwort vergessen“ geht so aber nicht für andere.
- **Für den richtigen Betrieb:** Unter **Authentication › Emails › SMTP Settings** einen E-Mail-Dienst eintragen (z. B. Brevo oder Resend) und **Confirm email** eingeschaltet lassen.

---

## 2. Webseite veröffentlichen (ca. 10 Minuten)

Der Code muss zuerst im Hauptzweig `main` liegen. Danach:

1. Öffne **netlify.com** und melde dich mit GitHub an.
2. **Add new project › Import an existing project › GitHub** und dieses Repository wählen.
3. **Base directory:** `lagerfuchs` (wichtig!). Alles andere wird automatisch erkannt.
4. Unter **Environment variables** eintragen:

   | Name | Wert |
   | --- | --- |
   | `VITE_SUPABASE_URL` | deine Projekt-Adresse |
   | `VITE_SUPABASE_KEY` | dein Publishable key |
   | `VITE_KONTAKT` | dein Name und deine E-Mail (steht auf der Datenschutzseite) |

5. **Deploy** klicken. Nach etwa einer Minute bekommst du eine Adresse wie `https://dein-name.netlify.app`.
6. Zurück in Supabase: **Authentication › URL Configuration**
   - **Site URL:** deine Netlify-Adresse
   - **Redirect URLs:** deine Netlify-Adresse mit `/**` am Ende, z. B. `https://dein-name.netlify.app/**`

**Fertig!** Öffne die Adresse, erstelle ein Konto und lege dein Lager an.

**Ohne App-Store aufs Handy:** Webseite öffnen, dann
- Android (Chrome): Menü **⋮ › Zum Startbildschirm hinzufügen**
- iPhone (Safari): **Teilen › Zum Home-Bildschirm**

Das sieht aus wie eine App und funktioniert auch offline.

---

## 3. Android-App

### Einfacher Weg: GitHub baut die App

1. Auf GitHub im Repository: **Settings › Secrets and variables › Actions › Reiter „Variables“ › New repository variable**. Lege an:
   - `VITE_SUPABASE_URL` und `VITE_SUPABASE_KEY` (wie oben)
   - `VITE_WEB_URL` = deine Netlify-Adresse (für Einladungslinks aus der App)
   - `VITE_KONTAKT` = wie oben
2. **Actions › Lagerfuchs Apps › Run workflow**.
3. Nach einigen Minuten den fertigen Lauf öffnen und unten **Lagerfuchs-Android** herunterladen.
4. ZIP entpacken, `Lagerfuchs.apk` aufs Handy kopieren, antippen und „Aus dieser Quelle zulassen“ bestätigen.

Dieses Repository ist öffentlich. Wer es findet, kann die APK ebenfalls herunterladen, sieht ohne Einladung aber keine Daten.

### Play Store

Dafür brauchst du ein Google-Entwicklerkonto (einmalig 25 $) und einen Computer mit **Android Studio** und **Node.js 24**.

```bash
cd lagerfuchs
cp .env.example .env      # Datei .env öffnen und Werte eintragen
npm install
npm run android           # baut alles und öffnet Android Studio
```

In Android Studio: **Build › Generate Signed App Bundle** › neuen Schlüssel anlegen › **release**. Die entstandene `.aab`-Datei lädst du in der Google Play Console hoch.

- **Schlüssel und Passwort gut sichern.** Ohne sie wird das Aktualisieren der App mühsam.
- Vor jedem Update in `android/app/build.gradle` `versionCode` um 1 erhöhen.
- Datenschutz-Adresse für den Store: `https://deine-adresse/#/datenschutz`

---

## 4. iPhone-App

Apple verlangt dafür einen **Mac** mit **Xcode**. Zum Testen auf dem eigenen iPhone reicht eine normale Apple-ID (die App läuft dann 7 Tage). Für den App Store brauchst du das Apple Developer Program (99 $ im Jahr).

```bash
brew install cocoapods    # nur beim ersten Mal
cd lagerfuchs
cp .env.example .env      # Datei .env öffnen und Werte eintragen
npm install
npm run ios               # baut alles und öffnet Xcode
```

In Xcode:

1. Links **App** anklicken › **Signing & Capabilities** › bei **Team** deine Apple-ID wählen.
2. iPhone per Kabel anschließen, oben auswählen und **▶** drücken.
3. App Store: **Product › Archive › Distribute App**.

**Ohne Mac** nimmst du auf dem iPhone die Webseite über „Zum Home-Bildschirm“.

> Vor dem ersten Hochladen in einen Store: `de.lagerfuchs.app` durch eine eigene Kennung ersetzen, z. B. `de.deinname.lagerfuchs`. Sie muss weltweit einmalig sein. Stellen: `capacitor.config.ts`, `android/app/build.gradle` (nur `applicationId`) und in Xcode **Bundle Identifier**.

---

## Bedienung in Kürze

- **Scannen:** Handy: großer Knopf in der Mitte. PC: USB-Handscanner funktioniert auf jeder Seite, dazu Webcam und Tastatur. Der Handscanner muss nach dem Code „Enter“ senden (ist meist so eingestellt).
- **Serienscan:** Auf „Serie“ stellen, dann bucht jeder Scan sofort +1 oder −1.
- **Offline:** Einfach weiterarbeiten. Oben steht, wie viele Änderungen warten. Sie werden automatisch übertragen, sobald wieder Internet da ist.
- **Zwei Leute entnehmen offline dasselbe:** Der Bestand bleibt bei 0 stehen, die Fehlmenge steht im Verlauf und du bekommst einen Hinweis zum Nachzählen.
- **Inventur:** Zählen geht offline und zu mehreren. Abschließen kann nur ein Admin mit Internet.
- **Rollen:** *Admin* darf alles. *Mitarbeiter* bucht, legt an und zählt. *Nur ansehen* ändert nichts.

## Wenn etwas nicht klappt

| Problem | Lösung |
| --- | --- |
| „Fast fertig: Datenbank verbinden“ | Werte aus Schritt 2.4 fehlen. Eintragen und in Netlify neu veröffentlichen. |
| „Die Datenbank ist noch nicht eingerichtet“ | SQL-Datei aus Schritt 1.3 ausführen. |
| Keine E-Mail kommt an | Siehe „E-Mails“ in Schritt 1. |
| Link in der E-Mail führt ins Leere | Site URL und Redirect URLs in Schritt 2.6 prüfen. |
| Kamera bleibt schwarz | Kamera im Browser erlauben. Sie geht nur über `https://`. |
| Keine Vibration auf dem iPhone | Geht dort nur in der echten App, Safari erlaubt es nicht. |
| Nach längerer Pause keine Verbindung | Kostenlose Supabase-Projekte schlafen nach etwa einer Woche ohne Nutzung ein. Im Dashboard auf **Restore** klicken. |

## Für Entwickler

```bash
npm run dev           # lokal starten
npm run build:demo    # Vorschau mit Beispieldaten ohne Server → dist-demo/index.html
npm test              # Tests für Logik und Offline-Abgleich
npx supabase start    # lokales Supabase (braucht Docker)
npm run test:server   # prüft Zugriffsregeln, Buchungen und Echtzeit dagegen
```

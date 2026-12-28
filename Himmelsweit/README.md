# Himmelsweit

Flugsimulator für Windows in Unreal Engine 5.7 (C++ und Blueprints): die echte Erde, echte Flughäfen, echtes Wetter und eine richtige Flugphysik.

## Stand

| Teil | Geschrieben | Geprüft |
|---|---|---|
| Flugphysik, Autopilot, Steuerhilfe, Landebewertung, Missionen, Karriere, Flughafendaten, Wetterauswertung, Ton, Flugzeugmodelle | ja | ja, automatisch (111 Prüfungen, echte JSBSim-Flüge) |
| Aussehen von Flugzeugen, Cockpitsicht, Instrumenten und Fluganzeige | ja | als Bild mit einem Ersatz-Renderer |
| Unreal-Teil: Welt, Himmel, Flugzeug, Menüs | ja | nur auf Schreib- und Typfehler, mit nachgebauten Unreal-Kopfdateien |
| Übersetzen, Starten und Aussehen in Unreal, Paket für Windows, 60 Bilder pro Sekunde | – | **noch nicht** |

Das Projekt entstand auf einem Linux-Rechner ohne Unreal und ohne Grafikkarte. Der erste Lauf auf deinem PC ist deshalb auch der erste echte Test. Es ist normal, wenn dabei noch Fehler auftauchen: Kopiere die roten Zeilen und schicke sie Claude.

## Was du selbst machen musst

Rechne mit etwa 150 GB freiem Platz. Schritt 1 bis 4 machst du nur einmal.

### 1. Programme installieren
1. **Visual Studio Community** (kostenlos, visualstudio.microsoft.com). Setze im Installer den Haken bei **„Spieleentwicklung mit C++“**.
2. **Epic Games Launcher** (epicgames.com). Dort links **Unreal Engine** > oben **Bibliothek** > **+** > Version **5.7** installieren.
3. **Cesium for Unreal** (kostenlos, fab.com, Suche „Cesium for Unreal“). In die Bibliothek legen, dann im Launcher unter **Bibliothek > Fab-Bibliothek** auf **In Engine installieren** > 5.7.

### 2. Zugang zur Landschaft holen
1. Kostenloses Konto auf **ion.cesium.com** anlegen.
2. Oben **Asset Depot** öffnen und bei diesen drei Einträgen auf **Add to my assets** klicken: **Cesium World Terrain**, **Bing Maps Aerial**, **Google Photorealistic 3D Tiles**.
3. Oben **Access Tokens** > **Create token**, Name „Himmelsweit“, Haken nur bei **assets:read**, erstellen und den langen Text kopieren. Das ist dein Schlüssel.

Den Schlüssel trägst du später **nur im Spiel** ein. Er landet in `%LOCALAPPDATA%\Himmelsweit\schluessel.ini`, also außerhalb des Projekts. Benutze im Unreal-Editor **nicht** das Cesium-Fenster zum Anmelden: Es würde den Schlüssel in eine Projektdatei schreiben.

### 3. Projekt holen
Auf GitHub den Zweig `claude/hopeful-hamilton-n4rdfq` wählen > **Code** > **Download ZIP**. Entpacke es in einen kurzen Pfad ohne Umlaute, zum Beispiel `C:\Spiele`.

### 4. Einrichten
Doppelklick auf **`Einrichten.bat`** im Ordner `Himmelsweit`. Das Skript sucht die Programme, baut die Flugphysik, übersetzt den Code und legt Materialien und Blueprint an. Fehlt etwas, sagt es auf Deutsch, was.

### 5. Starten
1. Doppelklick auf **`Himmelsweit.uproject`**. Beim ersten Mal rechnet Unreal lange an „Shadern“.
2. Oben auf den grünen **Play**-Pfeil klicken. Die Karte im Editor ist leer; die Welt entsteht erst beim Spielen.
3. Im Spiel **Einstellungen** > Schlüssel einfügen > **Speichern**.
4. **Freier Flug** > Flughafen auf der Karte wählen > **ABHEBEN**.

### 6. Fertiges Spiel bauen
Editor schließen, Doppelklick auf **`Paket_bauen.bat`**. Danach liegt das Spiel in `Paket\Windows\Himmelsweit.exe`. Zum Weitergeben den ganzen Ordner `Paket\Windows` als ZIP verpacken. Jeder Mitspieler braucht einen eigenen Cesium-Schlüssel.

### Wenn du magst
- **DLSS** (nur GeForce RTX): NVIDIA-DLSS-Plugin für Unreal 5.7 von developer.nvidia.com laden und nach `Himmelsweit\Plugins` entpacken. Danach erscheint DLSS in den Einstellungen.
- **Farben des Flugzeugs**: im Editor unten im Inhaltsbrowser `Himmelsweit/Blueprints/BP_HimFlugzeug` öffnen, oben **Klassenstandards**, rechts **Lack** und **Zierfarbe** ändern, **Kompilieren** und **Speichern**.
- **Andere Satellitenbilder**: in `schluessel.ini` eine Zeile `CESIUM_BILD_ASSET=3954` ergänzen (Beispiel: Sentinel-2) und den Eintrag im Asset Depot hinzufügen.

## Steuerung

Y halten: Anlasser. N: Lichter. Rücktaste: Flug neu starten. Alles ist im Spiel unter **Einstellungen** frei belegbar, auch Joystick- und Schubhebelachsen.

| Taste | Wirkung | Taste | Wirkung |
|---|---|---|---|
| W / S | Nase runter / hoch | F / R | Klappen aus / ein |
| A / D | links / rechts rollen | G | Fahrwerk |
| Q / E | Seitenruder | X halten | Bremsklappen |
| Umschalt / Strg | mehr / weniger Schub | Bild auf / ab | Trimmung |
| B | Bremse | Z | Autopilot |
| P | Parkbremse | Ziffernblock | Autopilot-Werte |
| T | Triebwerk an / aus | C | Kamera |
| M | Maussteuerung | V | Zoom |
| H | Anzeigen aus / ein | Esc | Pause |

Rechte Maustaste halten: umsehen. Im Cockpit kannst du Schalter anklicken und am Schubhebel ziehen; Klappen, Schub und Autopilot-Werte reagieren aufs Mausrad.

## Aufbau

- `Source/HimmelsweitCore` – Rechenkern ohne Unreal: Flugphysik (JSBSim), Autopilot, Flughäfen, Wetter, Missionen, Ton, Flugzeugmodelle
- `Source/Himmelsweit` – Unreal-Teil: Welt (Cesium), Flughäfen, Himmel, Flugzeug mit Cockpit, Menüs
- `Content/Flugdaten` – Flugzeuge, 13 090 Flughäfen, Weltkarte
- `Content/Python` – legt Materialien und Blueprint beim ersten Öffnen an
- `Tests` – Prüfungen des Rechenkerns: `cmake -S Tests -B Tests/build && cmake --build Tests/build -j && ctest --test-dir Tests/build -j4`

## Bekannte Grenzen

- Der Mond steht vereinfacht der Sonne gegenüber.
- Gewässer als Startplatz und Bodenverkehr gibt es nicht.
- Google-Städte enthalten echte Gebäude an Flughäfen; nahe an der Bahn können Reste davon stehen bleiben.
- Das Laden der Landschaft hängt von deiner Internetleitung ab.

## Quellen und Lizenzen

| Quelle | Lizenz / Hinweis |
|---|---|
| JSBSim 1.3.3 | LGPL 2.1; wird beim Einrichten geladen. Wer das Spiel weitergibt, muss den Lizenztext beilegen und das Austauschen der Bibliothek ermöglichen (z. B. durch dieses Projekt) |
| Cesium for Unreal, Cesium ion | Apache 2.0; Dienst mit kostenlosem Kontingent, für kommerzielle Nutzung Bedingungen prüfen |
| Satellitenbilder, Google 3D Tiles | Nutzungsbedingungen der Anbieter; Quellenangaben erscheinen im Flug und müssen sichtbar bleiben |
| OurAirports | gemeinfrei |
| Natural Earth (Weltkarte) | gemeinfrei |
| Open-Meteo (Wetter) | CC BY 4.0, kostenlos nur für nichtkommerzielle Nutzung |

Flugzeuge, Namen, Töne und Menüs sind eigene Arbeiten.

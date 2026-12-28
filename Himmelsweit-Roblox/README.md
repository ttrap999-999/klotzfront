# Himmelsweit für Roblox

Flugsimulator mit sechs Flugzeugen, drei Flughäfen, Stadt, Bergen, Meer, Wetter, Schaden, Aufträgen und Mehrspieler. Die Flugzeuge sind echte, freie 3D-Modelle (Quellen und Bedingungen: [LIZENZEN.md](LIZENZEN.md)). Cockpit, Gelände, Städte und Wetter berechnet das Spiel selbst in Luau.

## Starten

1. `Himmelsweit.rbxl` herunterladen und mit Roblox Studio öffnen. Alle Skripte liegen schon an der richtigen Stelle.
2. **F5** drücken.
3. Vor dem Veröffentlichen zwei Schalter setzen (Experience Settings › Security):
   - **Allow Mesh / Image APIs**: ohne ihn erscheinen nur einfache Ersatzmodelle.
   - **Enable Studio Access to API Services**: ohne ihn wird in Studio nicht gespeichert.

## Welches Skript wohin gehört

Nur nötig, wenn du die Skripte von Hand einfügst. Lege an jedem Ort einen Ordner namens `Himmelsweit` an.

| Ort in Studio | Dateien | Art |
|---|---|---|
| ReplicatedStorage › Himmelsweit | `src/Gemeinsam`: Konfig, Flugzeuge, Flugmodell, Autopilot, Geometrie, FlugzeugForm, FlugzeugModell, CockpitForm, Welt, Schaden, Missionen | ModuleScript |
| ReplicatedStorage › Himmelsweit › Modelle | `src/Gemeinsam/Modelle`: je Flugzeug ein ModuleScript (`init`), darin die Datenpakete (`N_…`, `S0_…`) als Kinder | ModuleScript |
| ServerScriptService › Himmelsweit | `src/Server/Start` | **Script** |
| ServerScriptService › Himmelsweit | `src/Server`: WeltBau, Daten, Flotte, Wetter | ModuleScript |
| StarterPlayer › StarterPlayerScripts › Himmelsweit | `src/Client/Start` | **LocalScript** |
| StarterPlayer › StarterPlayerScripts › Himmelsweit | `src/Client`: Netze, Textur, FlugzeugAnsicht, Cockpit, Anzeigen, Steuerung, Flug, Kamera, Himmel, Landschaft, Effekte, Ton, Oberflaeche | ModuleScript |
| ReplicatedFirst › Himmelsweit | `src/Zuerst/Ladebild` | **LocalScript** |

Die Einstellungen von Workspace (StreamingEnabled) und Lighting stehen in `default.project.json`.

## Steuerung

| | Tastatur | Gamepad | Touch |
|---|---|---|---|
| Steuern | W A S D | linker Stick | Kreis links |
| Seitenruder | Q E | LB RB | am Boden: Kreis links |
| Schub | Umschalt / Strg | RT / LT | Regler rechts |
| Bremsen | B | A | Bremse |
| Klappen | F / V | X | Klappen |
| Fahrwerk | G | B | Fahrwerk |
| Tempomat | T, Tempo mit Bild auf/ab | – | Tempomat |
| Autopilot | Z, Kurs und Höhe mit Pfeiltasten | Steuerkreuz unten | Autopilot |
| Route zum Ziel mit Landung | N | linken Stick drücken | Route |
| Kamera | C | Y | Kamera |
| Menü | M | Ansicht-Taste | Menü |

Im Cockpit lassen sich Hebel, Schalter und Drehknöpfe anklicken; das Mausrad dreht die Knöpfe.

## Grafik

| Technik | Wo |
|---|---|
| Procedural Modeling | Cockpits, Fahrwerk der Boeing-Jets und des A350, Berge, Stadt, Bäume: `Geometrie`, `CockpitForm`, `FlugzeugForm`, `Landschaft` |
| PBR Materials | Farbe, Normalen, Rauheit und Metall je Flugzeug: `Textur` (Stufen Hoch und Ultra) |
| GPU Instancing | gleiche Netze und Materialien werden gemeinsam gezeichnet: `Netze` |
| Rain Particles | Regen und Tropfen: `Himmel` |
| Motion Blur | bei schnellen Drehungen: `Kamera`, `Himmel` (Stufen Hoch und Ultra) |

## Anpassen

- Steht die Lackierung in Studio auf dem Kopf, `Konfig.BILD_KOPFUEBER` auf `true` stellen.
- Preise, Münzen, Tageslänge und Grafikstufen: `Konfig`.
- Töne: `Konfig.TOENE`. Voreingestellt sind Dateien aus der Roblox-Installation; eigene Töne als `rbxassetid://…` eintragen.
- Keine API-Schlüssel in die Skripte schreiben. Das Spiel braucht keine.

## Namen der Hersteller

Airbus, Boeing, Cessna und ATR sind Marken ihrer Inhaber. Das Spiel nennt nur die Typen, zeigt keine Firmenlogos und steht in keiner Verbindung zu den Herstellern. Vor einer Veröffentlichung, mit der du Geld verdienst, solltest du die Nutzung klären oder in `Flugzeuge` eigene Namen eintragen.

## Tests

Die Tests laufen mit [Lune](https://github.com/lune-org/lune) ohne Studio. `Tests/motor.luau` bildet dafür einen Teil der Roblox-Engine nach; ein Test in Studio und auf echten Geräten bleibt nötig.

    lune run Tests/spiel.luau [flug|jet|atr|airbus|einfach|touch]
    lune run Tests/flug.luau C172
    lune run Tests/form.luau - A20N
    lune run Tests/cockpitform.luau
    lune run Tests/welt.luau

Spieldatei neu bauen mit [Rojo](https://rojo.space): `rojo build -o Himmelsweit.rbxl`

Flugzeugmodelle neu umwandeln (Python 3 mit numpy, scipy, pillow, zstandard, meshoptimizer, rectpack): die vier Quellen aus `LIZENZEN.md` klonen, dann

    python3 Werkzeuge/flugzeuge_bauen.py QUELLENORDNER VORSCHAUORDNER [C172 ATR72 …]

Im Quellenordner müssen sie als `Flightradar24/fr24-3d-models`, `legoboyvdlp/a320-family`, `fgmembers/atr-72-500` und `c172p-team/c172p` liegen.

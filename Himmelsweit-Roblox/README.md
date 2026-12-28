# Himmelsweit für Roblox

Flugsimulator mit sechs Flugzeugen, drei Flughäfen, Stadt, Bergen, Meer, Wetter, Schaden, Aufträgen und Mehrspieler. Alles ist in Luau geschrieben; Modelle, Texturen und Gelände werden beim Spielen berechnet.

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
| ReplicatedStorage › Himmelsweit | `src/Gemeinsam`: Konfig, Flugzeuge, Flugmodell, Autopilot, Geometrie, FlugzeugForm, CockpitForm, Welt, Schaden, Missionen | ModuleScript |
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

## Anpassen

- Preise, Münzen, Tageslänge und Grafikstufen: `Konfig`.
- Töne: `Konfig.TOENE`. Voreingestellt sind Dateien aus der Roblox-Installation; eigene Töne als `rbxassetid://…` eintragen.
- Keine API-Schlüssel in die Skripte schreiben. Das Spiel braucht keine.

## Namen der Hersteller

Airbus, Boeing, Cessna und ATR sind Marken ihrer Inhaber. Das Spiel nennt nur die Typen, zeigt keine Firmenlogos und steht in keiner Verbindung zu den Herstellern. Vor einer Veröffentlichung, mit der du Geld verdienst, solltest du die Nutzung klären oder in `Flugzeuge` eigene Namen eintragen.

## Tests

Die Tests laufen mit [Lune](https://github.com/lune-org/lune) ohne Studio. `Tests/motor.luau` bildet dafür einen Teil der Roblox-Engine nach; ein Test in Studio und auf echten Geräten bleibt nötig.

    lune run Tests/spiel.luau [flug|jet|atr|airbus|einfach|touch]
    lune run Tests/flug.luau C172
    lune run Tests/form.luau
    lune run Tests/cockpitform.luau
    lune run Tests/welt.luau

Spieldatei neu bauen mit [Rojo](https://rojo.space): `rojo build -o Himmelsweit.rbxl`

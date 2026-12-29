# REIHE 13 – Horror-Map für Fortnite (UEFN)

1 bis 4 Spieler, etwa 15 Minuten, Ich-Sicht, 2 Enden.

> **Ehrlich vorab:** Der Verse-Code ist nur mit meinem eigenen Prüfer getestet. Mit dem echten UEFN-Compiler lief er noch nie, denn UEFN gibt es nur für Windows. Zeigt UEFN rote Fehler, schick sie mir. Einzelne Menünamen können in deiner Version etwas anders heißen.

## Die Story

Du fliegst nachts mit deiner kleinen Schwester **Mia** nach Hause. Du sitzt auf 13B, sie auf 13A mit ihrem Stoffhasen **Herr Löffel**. Dann stürzt das Flugzeug ab. Als du aufwachst, ist ihr Platz leer, aber der Gurt ist noch zu.

| Kapitel | Was passiert | Schreckmoment |
|---|---|---|
| 1 Flugzeug | Mia redet mit dir, das Licht flackert | Strom weg, Feuer am Fenster, Mia starrt dich an |
| 2 Wald | 3 Spuren am Wrack finden | Gestalt zwischen den Bäumen, Mia am Stolleneingang |
| 3 Stollen | Mit der Taschenlampe tiefer gehen | Das Wesen kommt mit jedem Flackern näher, dann ist es direkt vor dir |
| 4 Kofferhalle | 3 Sicherungen finden, das Wesen sucht dich | Erwischt es dich: Gesicht-Schreck, zurück zum Eingang |
| 5 Höhle | Mia sitzt allein im Lichtstrahl auf Reihe 13 | Du entscheidest: loslassen oder mitnehmen |

Dazu kommt in Kapitel 2 bis 4 alle 45 bis 85 Sekunden ein zufälliger Schreck. Es gibt drei Arten, nie zweimal dieselbe nacheinander.

**Die Wahrheit (Spoiler):** Mia ist schon vor einem Jahr abgestürzt. Das Wesen benutzt ihre Stimme.

## Schritt 1: Projekt anlegen
1. UEFN starten, **Blank** wählen, Name `Reihe13`, **Create**.
2. Im **Outliner** alles aus der Vorlage löschen, was man sieht (Boden, Spawnpunkte).

## Schritt 2: Dateien importieren
1. Unten im **Content Browser** drei Ordner anlegen: `Texturen`, `Meshes`, `Toene`.
2. Aus der ZIP `assets/Texturen` alle Bilder in den Ordner `Texturen` ziehen.
3. Alle Texturen mit `_N` markieren, Rechtsklick → **Asset Actions → Edit Selection in Property Matrix**, `Compression Settings: Normalmap`.
4. Alle mit `_ORM` markieren: `sRGB` aus, `Compression Settings: Masks`.
5. `assets/Toene` in den Ordner `Toene` ziehen.
6. `assets/Meshes` in den Ordner `Meshes` ziehen. Im Fenster: **Combine Meshes aus**, **Import Materials an**, `Normal Import Method: Import Normals`, `Import Uniform Scale: 1`.

## Schritt 3: Materialien
UEFN legt beim Import die `MI_…`-Materialien an. Die Werte stehen in `MATERIALIEN.md`.
- **Mit Textur:** Material doppelt anklicken, die drei Texturen hineinziehen. `_BC` mal Tönung (Knoten **Multiply**) → **Base Color**, `_N` → **Normal**, bei `_ORM` den grünen Ausgang → **Roughness** und den blauen → **Metallic**.
- **Nur Farbe:** `Constant3Vector` → **Base Color**, `Constant` → **Roughness**. Bei „Leuchten“ zusätzlich Farbe mal Stärke → **Emissive Color**.
- Bei `MI_Haar`, `MI_Regenjacke` und `MI_Nadeln` **Two Sided** anschalten.

## Schritt 4: Kollision
1. Alle Meshes markieren, die **nicht** mit `SM_Prop_` anfangen → **Property Matrix** → `Collision Complexity: Use Complex Collision As Simple`.
2. `SM_Wald_Flammen` und alle `SM_Prop_`-Meshes außer `SM_Prop_Tor`: Kollision entfernen (Mesh öffnen, **Collision → Remove Collision**).
3. `SM_Prop_Tor`: **Collision → Add Box Simplified Collision**.

## Schritt 5: Orte aufstellen
Alle Meshes aus `Ort_flug`, `Ort_wald`, `Ort_stollen`, `Ort_halle` und `Ort_hoehle` in die Szene ziehen. Rechts bei **Location** überall `0 / 0 / 0` eintragen. Sie sitzen dann von selbst richtig. Die Orte liegen je 100 Meter auseinander.

**Größe prüfen:** Der Stollen muss 22 Meter lang sein (2200 Einheiten). Ist alles 100-mal zu klein, beim Import `Import Uniform Scale: 100` nehmen.

## Schritt 6: Figuren zu Props machen
Rechtsklick auf jedes Mesh → **Scripted Asset Actions → Convert to Prop**: Wesen_Steht, Wesen_Greift, Mia_Sitzt, Mia_Starrt, Mia_Steht, Hase, Tor. Danach diese Props (nicht die Meshes) mit den Werten aus `GERAETE.md` aufstellen.

## Schritt 7: Geräte aufstellen
Alle Geräte mit Position und Einstellungen stehen in `GERAETE.md`. Gerät im Content Browser unter **Fortnite → Devices** suchen, in die Szene ziehen, Name, Position und Einstellungen eintragen.

## Schritt 8: Verse-Code
1. Menü **Verse → Verse Explorer**, Rechtsklick auf das Projekt → **Add new Verse file**, leere Datei `reihe13_hud`. Inhalt aus `verse/reihe13_hud.verse` hineinkopieren.
2. Dasselbe mit `reihe13_spiel_device`.
3. **Verse → Build Verse Code**. Unten muss ein grüner Haken erscheinen.
4. Das Gerät `reihe13_spiel_device` aus dem Content Browser auf `0 / 0 / 0` stellen.

## Schritt 9: Verknüpfen
Das Gerät anklicken und rechts eintragen:

| Feld | Was hinein muss (genau diese Reihenfolge) |
|---|---|
| Knoepfe (10) | Knopf_0_Jacke, Knopf_1_Bordkarte, Knopf_2_Hase, Knopf_3_Sicherung, Knopf_4_Sicherung, Knopf_5_Sicherung, Knopf_6_Liste, Knopf_7_Kasten, Knopf_8_Loslassen, Knopf_9_Mitnehmen |
| WesenSteht, WesenGreift, MiaSitzt, MiaStarrt, MiaSteht, Hase, HallenTor | der Prop mit demselben Namen |
| FlugKamera / Taschenlampe / RundenEnde | Flug_Kamera / Taschenlampe / Runden_Ende |
| LichtFlugzeug (3) | Licht_Flug_1 bis 3 |
| LichtFeuerFenster (2) | Licht_Feuer_1 und 2 |
| LichtStollen (3) | Licht_Stollen_1 bis 3 |
| LichtHalle (3) | Licht_Halle_1 bis 3 |
| TonSchreie (4) | Ton_Schrei_1 bis 4 |
| TonFluestern, TonHerz, TonKnarren, TonMotor, TonAbsturz, TonGong, TonFund | der Ton mit demselben Namen |

## Schritt 10: Grafik wie im Video
1. Gerät **Day Sequence**: Nacht, `Sun Intensity 0`, Mond sehr schwach und blau.
2. Nebel: `Fog Density` hoch, Farbe dunkles Blaugrau (R 40 G 52 B 64), **Volumetric Fog** an.
3. **Post Process Volume** mit `Infinite Extent`:
   - `Exposure`: Metering Mode **Manual**. Sonst hellt UEFN die Dunkelheit wieder auf.
   - `Saturation 0.75`, `Contrast 1.15`, `Vignette 0.7`, `Film Grain 0.25`, `Chromatic Aberration 0.5`
4. **Project Settings:** Lumen anlassen. Handys nutzen es nicht, darum sind die wichtigen Lichter eigene Geräte.
5. Schönere Flammen: Im Content Browser nach **Fire** suchen und Feuer von Fortnite auf die Flammen im Wald stellen.

## Schritt 11: Inseleinstellungen (Island Settings)
Max Players 4, Teams **Cooperative**, Spawn Limit unbegrenzt, Fall Damage aus, Allow Building **None**, Start With Pickaxe aus, HUD (Minimap, Lebensanzeige) aus, Time Limit aus, Rounds 1.

## Schritt 12: Speicher prüfen
**Launch Session**, dann **Project → Launch Memory Calculation**. Grenze: 100.000 Einheiten. Zu viel? Zuerst die Texturen auf `Maximum Texture Size 512` stellen. Ruckelt der Wald auf dem Handy, bei `SM_Wald_Baeume_…` im Mesh **LOD Group** anschalten.

## Testliste

**Vorher:** Am Verse-Gerät `Testmodus` anschalten. Der Flug wird kürzer, und alle 10 Sekunden kommt ein Schreck.

**1 Spieler**
- [ ] Du siehst Mia neben dir, nicht deine Figur von außen
- [ ] Licht aus, Mia starrt dich an, Schrei, schwarzer Bildschirm
- [ ] Im Wald: Taschenlampe in der Hand, sie leuchtet. (Im Forum gab es dazu einen Fehlerbericht.)
- [ ] 3 Spuren zählen hoch, nach der 2. steht die Gestalt zwischen den Bäumen
- [ ] Aus dem Wald laufen bringt dich zum Wrack zurück
- [ ] Im Stollen kommt das Wesen in 4 Schritten näher
- [ ] Beim Gesicht-Schreck siehst du wirklich das Gesicht. Ist es zu hoch oder zu tief, die Zahl `215.0` in `GesichtSchreck` ändern
- [ ] In der Halle: fangen lassen, du landest am Eingang, Sicherungen bleiben
- [ ] Tor geht erst mit 3 Sicherungen auf
- [ ] Beide Enden spielen, danach endet die Runde

**2 Spieler**
- [ ] Beide sehen dieselbe Szene und dieselben Texte
- [ ] Einer wird gefangen, der andere spielt normal weiter
- [ ] Einer verlässt das Spiel, es läuft weiter
- [ ] Jemand kommt später dazu und landet im richtigen Kapitel mit Taschenlampe

**4 Spieler**
- [ ] Alle starten ohne ineinander zu stecken
- [ ] Alle kommen durch Stollen und Halle
- [ ] Läuft flüssig auf Handy und Konsole

## Veröffentlichen
Beim Fragebogen zur Altersfreigabe Horror, Schreckmomente und Blitzlicht ehrlich angeben. Die Warnung am Anfang der Map drin lassen.

## Rechte
Story, Figuren, Orte, Töne und Code sind neu gemacht. Aus der Map im Video ist nichts übernommen, nur die Stimmung. Die Material-Fotos stammen von [Poly Haven](https://polyhaven.com) (CC0, frei nutzbar).

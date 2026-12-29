# REIHE 13 – Horror-Map für Fortnite (UEFN)

1 bis 4 Spieler, Ich-Sicht, 8 Orte, 5 Rätsel, 3 Enden. Geschätzt 35 Minuten beim ersten Mal, etwa 12 Minuten, wenn man alles schon kennt (`test/spielzeit.py`).

> **Ehrlich vorab:** Der Verse-Code ist nur mit meinem eigenen Prüfer getestet. Mit dem echten UEFN-Compiler lief er noch nie, denn UEFN gibt es nur für Windows. Zeigt UEFN rote Fehler, schick sie mir. Einzelne Menünamen können in deiner Version etwas anders heißen.

> **Sprache:** Alle Texte und Schilder in der Map sind auf Englisch, dort heißt sie **ROW 13**. Diese Anleitung bleibt auf Deutsch.

## Die Story

Du fliegst nachts mit deiner kleinen Schwester **Mia** nach Hause. Du sitzt auf 13B, sie auf 13A mit ihrem Stoffhasen **Mr. Spoon**. Dann stürzt das Flugzeug ab. Als du aufwachst, ist ihr Platz leer, aber der Gurt ist noch zu.

| Kapitel | Was passiert | Schreckmoment |
|---|---|---|
| 1 Flugzeug | Mia redet mit dir, das Licht flackert | Strom weg, Feuer am Fenster, Mia starrt dich an |
| 2 Wald | 5 Spuren am Wrack finden, das Gitter zum Stollen ist zu | Gestalt zwischen den Bäumen |
| 3 Forsthaus | Benzin holen, Strom anmachen, Hilfe rufen, Tresor knacken | Etwas läuft ums Haus und will rein |
| 4 Stollen | Mit der Taschenlampe tiefer gehen | Das Wesen kommt mit jedem Flackern näher |
| 5 Schlafkammern | 6 Räume, 4 kleine Escape-Rooms, daraus der Code für die Stahltür | Die Tür vom Kinderzimmer fällt zu |
| 6 Kofferhalle | 3 Sicherungen und Mias Koffer finden | Das Wesen sucht dich |
| 7 Schacht 13 | Labyrinth, 3 Ventile öffnen, dann der Aufzug | Jedes Ventil ist laut |
| 8 Höhle | Mia sitzt allein auf Reihe 13 | Der große Schreck: Licht aus, Mia weg, „Tickets, please.“ |
| Flucht | Durch Kammern, Stollen und Wald zurück | Es rennt hinter dir her |

Dazu kommt in den meisten Kapiteln alle 45 bis 85 Sekunden ein zufälliger Schreck (5 Arten).

### Lösungen (Spoiler)

| Rätsel | Hinweis | Lösung |
|---|---|---|
| Tresor im Forsthaus | Zettel auf dem Tisch: Fenster, Betten, Stühle zählen | 6 1 2 |
| Kinderzimmer | Zettel: Sonne, Meer, Gras | Gelb, Blau, Grün |
| Wartehalle | Bordkarte: Mias Sitz | 13A |
| Geburtstag | Kerzen auf dem Kuchen zählen | 7-mal klingeln, dann warten |
| Archiv | Letzter Eintrag im Dienstbuch (Schlafsaal) | 1913 |
| Stahltür | Die 3 Ziffern aus Kinderzimmer, Wartehalle und Geburtstag | Jede Runde anders |

- **Die Wahrheit:** Flug 1313 ist schon vor einem Jahr abgestürzt. Mia war allein darin, du hattest verschlafen. Das Wesen ist der Schaffner Konrad Vahl, dessen Grubenbahn 1913 nie wieder hochkam.
- **Ende 1 „Let Go“:** Mia gehen lassen und fliehen.
- **Ende 2 „Row 13 Never Arrives“:** Mia mitnehmen.
- **Geheimes Ende „Last Stop“:** Alle 5 Aufzeichnungen lesen (3 im Forsthaus, 2 in den Schlafkammern), dann in der Höhle den Namen rufen.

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
Das ist der längste Schritt: 131 Materialien. **Tipp:** Bau ein Material `M_Basis` mit drei Texture Parameters. Mach dann für jedes Poly-Haven-Möbel (`MI_PH_…`) mit Rechtsklick → **Create Material Instance** eine Kopie und tausche nur die Bilder.

UEFN legt beim Import die `MI_…`-Materialien an. Die Werte stehen in `MATERIALIEN.md`.
- **Mit Textur:** Material doppelt anklicken, die drei Texturen hineinziehen. `_BC` mal Tönung (Knoten **Multiply**) → **Base Color**, `_N` → **Normal**, bei `_ORM` den grünen Ausgang → **Roughness** und den blauen → **Metallic**.
- **Nur Farbe:** `Constant3Vector` → **Base Color**, `Constant` → **Roughness**. Bei „Leuchten“ zusätzlich Farbe mal Stärke → **Emissive Color**.
- **Feuer (`MI_Flamme`):** Neues Material mit `Blend Mode: Additive`, `Shading Model: Unlit`, **Two Sided** an. Knoten **FlipBook** (Number of Rows 8, Number of Columns 8) mit der Textur `T_Flamme` als Texture Object. Als Animation Phase: Knoten **Time** mal `0.4`. Ergebnis mal `5` → **Emissive Color**.
- Bei `MI_Haar`, `MI_Regenjacke` und `MI_Nadeln` **Two Sided** anschalten.

## Schritt 4: Kollision
1. Alle Meshes markieren, die **nicht** mit `SM_Prop_` anfangen → **Property Matrix** → `Collision Complexity: Use Complex Collision As Simple`.
2. `SM_Wald_Flammen` und alle `SM_Prop_`-Meshes außer `SM_Prop_Tor`, `SM_Prop_Gitter`, `SM_Prop_Stahltuer` und `SM_Prop_Zimmertuer`: Kollision entfernen (Mesh öffnen, **Collision → Remove Collision**).
3. Bei diesen vier Türen: **Collision → Add Box Simplified Collision**.

## Schritt 5: Orte aufstellen
Alle Meshes aus `Ort_flug`, `Ort_wald`, `Ort_stollen`, `Ort_halle`, `Ort_hoehle`, `Ort_huette`, `Ort_kammern` und `Ort_schacht` in die Szene ziehen. Rechts bei **Location** überall `0 / 0 / 0` eintragen. Sie sitzen dann von selbst richtig. Die Orte liegen je 100 Meter auseinander.

**Größe prüfen:** Der Stollen muss 22 Meter lang sein (2200 Einheiten). Ist alles 100-mal zu klein, beim Import `Import Uniform Scale: 100` nehmen.

## Schritt 6: Figuren zu Props machen
Rechtsklick auf jedes Mesh → **Scripted Asset Actions → Convert to Prop**: Wesen_Steht, Wesen_Greift, Mia_Sitzt, Mia_Starrt, Mia_Steht, Hase, Tor, Gitter, Stahltuer, Zimmertuer. Danach diese Props (nicht die Meshes) mit den Werten aus `GERAETE.md` aufstellen.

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
| Knoepfe (60) | Alle Buttons nach ihrer Nummer: `Knopf_0_…`, `Knopf_1_…` bis `Knopf_59_…` |
| WesenSteht, WesenGreift, MiaSitzt, MiaStarrt, MiaSteht, Hase, HallenTor, Gitter, Stahltuer, Zimmertuer | der Prop mit demselben Namen |
| FlugKamera / Taschenlampe / RundenEnde | Flug_Kamera / Taschenlampe / Runden_Ende |
| LichtFlugzeug (3) | Licht_Flug_1 bis 3 |
| LichtFeuerFenster (2) | Licht_Feuer_1 und 2 |
| LichtStollen (3) | Licht_Stollen_1 bis 3 |
| LichtHalle (3) | Licht_Halle_1 bis 3 |
| LichtHuette (3) | Licht_Huette_1 bis 3 |
| LichtKammern (6) | Licht_Kammern_1 bis 6 |
| LichtSchacht (5) | Licht_Schacht_1 bis 5 |
| LichtHoehle (1) | Licht_Strahl |
| TonSchreie (4) | Ton_Schrei_1 bis 4 |
| TonFluestern, TonHerz, TonKnarren, TonMotor, TonAbsturz, TonGong, TonFund, TonFunk, TonKlopfen, TonMetall, TonPfeife | der Ton mit demselben Namen |

## Schritt 10: Grafik wie im Video
1. Gerät **Day Sequence**: Nacht, `Sun Intensity 0`, Mond sehr schwach und blau.
2. Nebel: `Fog Density` hoch, Farbe dunkles Blaugrau (R 40 G 52 B 64), **Volumetric Fog** an.
3. **Post Process Volume** mit `Infinite Extent`:
   - `Exposure`: Metering Mode **Manual**. Sonst hellt UEFN die Dunkelheit wieder auf.
   - `Saturation 0.75`, `Contrast 1.15`, `Vignette 0.7`, `Film Grain 0.25`, `Chromatic Aberration 0.5`
4. **Project Settings:** Lumen anlassen. Handys nutzen es nicht, darum sind die wichtigen Lichter eigene Geräte.

## Schritt 11: Inseleinstellungen (Island Settings)
Max Players 4, Teams **Cooperative**, Spawn Limit unbegrenzt, Fall Damage aus, Allow Building **None**, Start With Pickaxe aus, HUD (Minimap, Lebensanzeige) aus, Time Limit aus, Rounds 1.

## Schritt 12: Speicher prüfen
**Launch Session**, dann **Project → Launch Memory Calculation**. Grenze: 100.000 Einheiten. Zu viel? Zuerst die Texturen auf `Maximum Texture Size 512` stellen, dann bei `Ort_wald` und `Ort_huette` (je rund 530.000 Dreiecke) in den großen Meshes **LOD Group** anschalten. Ruckelt der Wald auf dem Handy, bei `SM_Wald_Baeume_…` im Mesh **LOD Group** anschalten.

## Testliste

**Vorher:** Am Verse-Gerät `Testmodus` anschalten. Der Flug wird kürzer, und alle 10 Sekunden kommt ein Schreck.

**1 Spieler**
- [ ] Du siehst Mia neben dir, nicht deine Figur von außen
- [ ] Licht aus, Mia starrt dich an, Schrei, schwarzer Bildschirm
- [ ] Im Wald: Taschenlampe in der Hand, sie leuchtet. (Im Forum gab es dazu einen Fehlerbericht.)
- [ ] 5 Spuren zählen hoch, dabei steht die Gestalt zwischen den Bäumen
- [ ] Aus dem Wald laufen bringt dich zum Wrack zurück
- [ ] Im Stollen kommt das Wesen in 4 Schritten näher
- [ ] Beim Gesicht-Schreck siehst du wirklich das Gesicht. Ist es zu hoch oder zu tief, die Zahl `215.0` in `GesichtSchreck` ändern
- [ ] In der Halle: fangen lassen, du landest am Eingang, Sicherungen bleiben
- [ ] Tor geht erst mit 3 Sicherungen auf
- [ ] Forsthaus: 2 Kanister, Generator, Funk, dann Tresor `6 1 2`, Schlüssel öffnet das Gitter
- [ ] Zettel sind groß lesbar und gehen nach 9 Sekunden weg
- [ ] Kinderzimmer: Tür fällt zu und geht nach Gelb, Blau, Grün wieder auf (sonst nach 2 Minuten von selbst)
- [ ] Wartehalle, Geburtstag und Archiv lösen, danach geht die Stahltür mit den 3 Ziffern auf
- [ ] Schacht: 3 Ventile, dann fährt der Aufzug
- [ ] Höhle: Licht aus, Mia weg, großer Schreck, danach kommt das Licht wieder
- [ ] Flucht: nicht einholen lassen
- [ ] Alle 3 Enden spielen, danach endet die Runde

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
Story, Figuren, Orte, Töne und Code sind neu gemacht. Aus der Map im Video ist nichts übernommen, nur die Stimmung. Die Material-Fotos und viele Möbel, Steine, Farne, Lampen und Geräte stammen von [Poly Haven](https://polyhaven.com) (CC0, frei nutzbar).

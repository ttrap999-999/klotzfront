#!/usr/bin/env python3
"""Baut Content/Flugdaten/flughaefen.txt aus den gemeinfreien OurAirports-Daten.

Aufruf:  python Werkzeuge/flughaefen_bauen.py <ordner mit airports.csv und runways.csv>
Quelle:  https://github.com/davidmegginson/ourairports-data (Public Domain, taeglich aktualisiert)
"""
import csv
import math
import sys
from collections import defaultdict
from pathlib import Path

FT = 0.3048
quelle = Path(sys.argv[1])
ziel = Path(__file__).resolve().parent.parent / "Content" / "Flugdaten" / "flughaefen.txt"


def zahl(s, ersatz=None):
    try:
        v = float(s)
        return v if math.isfinite(v) else ersatz
    except ValueError:
        return ersatz


def belag(s):
    s = s.upper()
    if any(w in s for w in ("WATER", "WAT")):
        return "W"
    if any(w in s for w in ("ASP", "CON", "PEM", "BIT", "TAR", "PAVED", "MAC")) and "UNPAVED" not in s:
        return "P"
    if any(w in s for w in ("GRAV", "GRVL", "GRV", "DIRT", "SAND", "CLAY", "EARTH", "LATER", "UNPAVED", "SOIL", "GVL")):
        return "K"
    if any(w in s for w in ("GRASS", "TURF", "GRS", "GRE", "SOD")):
        return "G"
    return "K" if s else "G"


def abstand(la1, lo1, la2, lo2):
    r = math.radians
    h = math.sin(r(la2 - la1) / 2) ** 2 + math.cos(r(la1)) * math.cos(r(la2)) * math.sin(r(lo2 - lo1) / 2) ** 2
    return 2 * 6371008.8 * math.asin(math.sqrt(min(1, h)))


bahnen, verworfen = defaultdict(list), 0
with open(quelle / "runways.csv", encoding="utf-8") as f:
    for r in csv.DictReader(f):
        if r["closed"] == "1" or r["le_ident"].upper().startswith("H"):
            continue
        w = [zahl(r[k]) for k in ("le_latitude_deg", "le_longitude_deg", "he_latitude_deg", "he_longitude_deg")]
        if any(v is None for v in w):
            continue
        laenge, soll = abstand(*w), (zahl(r["length_ft"], 0) or 0) * FT
        # Grobe Datenfehler aussortieren: Endpunkte passen nicht zur angegebenen Laenge
        if not 350 <= laenge <= 6000 or (soll > 0 and not 0.7 <= laenge / soll <= 1.4):
            verworfen += 1
            continue
        art = belag(r["surface"])
        if art == "W":
            continue
        breite = (zahl(r["width_ft"], 0) or 0) * FT
        if not 8 <= breite <= 100:
            breite = 45 if laenge > 2200 else 30 if laenge > 1200 else 20
        t = lambda s: s.replace("\t", " ").strip()
        bahnen[r["airport_ref"]].append((t(r["le_ident"]), t(r["he_ident"]), w, zahl(r["le_elevation_ft"]), zahl(r["he_elevation_ft"]),
                                         breite, art, "1" if r["lighted"] == "1" else "0",
                                         zahl(r["le_displaced_threshold_ft"], 0) or 0, zahl(r["he_displaced_threshold_ft"], 0) or 0))

zeilen, n, m = ["# Quelle: OurAirports (Public Domain). Erzeugt von Werkzeuge/flughaefen_bauen.py"], 0, 0
with open(quelle / "airports.csv", encoding="utf-8") as f:
    for a in csv.DictReader(f):
        groesse = {"large_airport": "L", "medium_airport": "M", "small_airport": "S"}.get(a["type"])
        if not groesse or a["id"] not in bahnen:
            continue
        s = lambda k: a[k].replace("\t", " ").replace("\n", " ").strip()
        hoehe = (zahl(a["elevation_ft"], 0) or 0) * FT
        zeilen.append("\t".join(["A", s("ident"), groesse, s("name"), s("municipality"), s("iso_country"),
                                 f"{float(a['latitude_deg']):.6f}", f"{float(a['longitude_deg']):.6f}", f"{hoehe:.1f}"]))
        n += 1
        for le, he, w, ea, eb, br, art, licht, da, db in bahnen[a["id"]]:
            ea = hoehe if ea is None else ea * FT
            eb = hoehe if eb is None else eb * FT
            zeilen.append("\t".join(["R", le, he, f"{w[0]:.6f}", f"{w[1]:.6f}", f"{ea:.1f}", f"{w[2]:.6f}", f"{w[3]:.6f}", f"{eb:.1f}",
                                     f"{br:.0f}", art, licht, f"{da * FT:.0f}", f"{db * FT:.0f}"]))
            m += 1
ziel.parent.mkdir(parents=True, exist_ok=True)
ziel.write_text("\n".join(zeilen) + "\n", encoding="utf-8", newline="\n")
print(f"{n} Flughaefen, {m} Bahnen, {verworfen} fehlerhafte Bahnen verworfen, {ziel.stat().st_size / 1e6:.1f} MB")

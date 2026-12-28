#!/usr/bin/env python3
"""Baut die eigenen Bilddateien: Weltkarte (aus gemeinfreien Natural-Earth-Umrissen) und kachelbares Wolkenrauschen.

Aufruf:  python Werkzeuge/bilder_bauen.py <ordner mit ne_50m_*.geojson>      (braucht numpy und Pillow)
Quelle:  https://github.com/nvkelso/natural-earth-vector (Public Domain)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

wurzel = Path(__file__).resolve().parent.parent
B, H, SS = 4096, 2048, 2


def karte(quelle):
    pk = lambda ring: [((x + 180) / 360 * B * SS, (90 - y) / 180 * H * SS) for x, y, *_ in ring]
    lade = lambda n: json.loads((quelle / f"{n}.geojson").read_text(encoding="utf-8"))["features"]
    land = Image.new("L", (B * SS, H * SS), 0)
    d = ImageDraw.Draw(land)

    def flaechen(name, voll, loch):
        for f in lade(name):
            g = f["geometry"]
            if not g:
                continue
            for poly in ([g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]):
                d.polygon(pk(poly[0]), fill=voll)
                for ring in poly[1:]:
                    d.polygon(pk(ring), fill=loch)

    flaechen("ne_50m_land", 255, 0)
    flaechen("ne_50m_lakes", 0, 255)
    grenzen = Image.new("L", (B * SS, H * SS), 0)
    g2 = ImageDraw.Draw(grenzen)
    for f in lade("ne_50m_admin_0_boundary_lines_land"):
        g = f["geometry"]
        if not g:
            continue
        for linie in ([g["coordinates"]] if g["type"] == "LineString" else g["coordinates"]):
            g2.line(pk(linie), fill=255, width=2)
    m = np.asarray(land.resize((B, H), Image.LANCZOS), dtype=np.float32)[..., None] / 255
    gr = np.asarray(grenzen.resize((B, H), Image.LANCZOS), dtype=np.float32)[..., None] / 255
    saum = np.asarray(land.resize((B, H)).filter(ImageFilter.GaussianBlur(7)), dtype=np.float32)[..., None] / 255
    breite = np.abs(np.linspace(90, -90, H))[:, None, None]
    meer = np.array([18, 44, 74]) + saum * np.array([26, 52, 62])
    warm, kalt = np.array([74, 104, 82]), np.array([148, 164, 172])
    boden = warm + (kalt - warm) * np.clip((breite - 52) / 28, 0, 1)
    bild = meer * (1 - m) + boden * m
    bild = bild * (1 - gr * 0.45 * m) + np.array([210, 222, 214]) * gr * 0.45 * m
    for grad in range(-180, 180, 30):
        bild[:, int((grad + 180) / 360 * B)] += 9
    for grad in range(-60, 90, 30):
        bild[int((90 - grad) / 180 * H)] += 9
    ziel = wurzel / "Content" / "Flugdaten" / "weltkarte.jpg"
    Image.fromarray(np.clip(bild, 0, 255).astype(np.uint8)).save(ziel, quality=86)
    print(ziel, ziel.stat().st_size // 1024, "KB")


def rauschen(n=512, saat=7):
    """R = grosse Wolkenformen, G = feine Struktur, B = Verteilung; alles nahtlos kachelbar."""
    rng = np.random.default_rng(saat)

    def perlin(freq):
        g = rng.uniform(0, 2 * np.pi, (freq, freq))
        k = np.arange(n) * freq / n
        i, t = k.astype(int), k - k.astype(int)
        f = t * t * t * (t * (t * 6 - 15) + 10)
        def ecke(dx, dy):
            w = g[(i[None, :] + dx) % freq, (i[:, None] + dy) % freq]
            return np.cos(w) * (t[None, :] - dx) + np.sin(w) * (t[:, None] - dy)
        a = ecke(0, 0) + (ecke(1, 0) - ecke(0, 0)) * f[None, :]
        b = ecke(0, 1) + (ecke(1, 1) - ecke(0, 1)) * f[None, :]
        return a + (b - a) * f[:, None]

    def worley(freq):
        p = rng.random((freq, freq, 2))
        y, x = np.mgrid[0:n, 0:n] * freq / n
        cx, cy = x.astype(int), y.astype(int)
        best = np.full((n, n), 9.0)
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = p[(cx + dx) % freq, (cy + dy) % freq]
                best = np.minimum(best, np.hypot(cx + dx + q[..., 0] - x, cy + dy + q[..., 1] - y))
        return 1 - np.clip(best, 0, 1)

    def gleich(a):  # auf gleichverteilte Werte bringen, damit "Bedeckung" wirklich der Flaechenanteil ist
        r = np.empty(a.size)
        r[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size)
        return r.reshape(a.shape)

    gross = sum(perlin(4 * 2 ** o) / 2 ** o for o in range(5)) + 0.55 * worley(9) + 0.25 * worley(19)
    fein = sum(perlin(16 * 2 ** o) / 1.7 ** o for o in range(4)) + 0.5 * worley(40)
    weit = sum(perlin(2 * 2 ** o) / 2 ** o for o in range(3))
    rgb = np.stack([gleich(gross), gleich(fein), gleich(weit)], -1)
    ziel = wurzel / "Werkzeuge" / "Quellen" / "wolken_rauschen.png"
    ziel.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((rgb * 255).astype(np.uint8)).save(ziel)
    print(ziel, ziel.stat().st_size // 1024, "KB")


karte(Path(sys.argv[1]))
rauschen()

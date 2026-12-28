#!/usr/bin/env python3
"""Baut aus den freien FlightGear-/Flightradar24-Modellen (GPL-2) die Roblox-Netze in src/Gemeinsam/Modelle.

Aufruf:  python3 flugzeuge_bauen.py QUELLEN VORSCHAU [KENNUNG ...]
QUELLEN enthaelt: Flightradar24/fr24-3d-models, legoboyvdlp/a320-family, fgmembers/atr-72-500, c172p-team/c172p
Braucht: numpy scipy pillow rectpack zstandard meshoptimizer
Koordinaten im Ergebnis: x rechts, y oben, z hinten, Meter, Ursprung = Schwerpunkt.
"""
import sys, os, json, base64, math, glob
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageChops
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import rectpack, zstandard, meshoptimizer as mo
import lies_ac3d, lies_glb

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.join(HIER, "..", "src", "Gemeinsam", "Modelle")
SEITE = 1024
Image.MAX_IMAGE_PIXELS = None


# ---------- Einlesen ----------
class Stueck:
    """Dreiecke mit Eckwerten: P, N (n,3,3), U (n,3,2)"""
    def __init__(s, name, P, N, U, bild, farbe, alpha=1.0, stoff=""):
        s.name, s.P, s.N, s.U, s.bild, s.farbe, s.alpha, s.stoff = name, P, N, U, bild, farbe, alpha, stoff

    def nur(s, maske):
        return Stueck(s.name, s.P[maske], s.N[maske], s.U[maske], s.bild, s.farbe, s.alpha, s.stoff)


def glatt(P, winkel):
    """Eckennormalen: Flaechen mit kleinerem Knick als `winkel` werden verschliffen"""
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    l = np.linalg.norm(f, axis=1, keepdims=True)
    e = f / np.maximum(l, 1e-12)
    _, inv = np.unique(np.round(P.reshape(-1, 3), 4), axis=0, return_inverse=True)
    inv = inv.reshape(-1, 3)
    n = np.zeros_like(P)
    ordnung = np.argsort(inv.ravel(), kind="stable")
    grenzen = np.flatnonzero(np.diff(inv.ravel()[ordnung])) + 1
    cosw = math.cos(math.radians(winkel))
    for g in np.split(ordnung, grenzen):
        t = g // 3
        m = (e[t] @ e[t].T) >= cosw
        q = m.astype(float) @ f[t]
        n[t, g % 3] = q
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-12)
    return n


def lies_ac(pfad, ordner):
    mats, objekte = lies_ac3d.lade(pfad)
    aus = []
    for o in objekte:
        nach = {}
        for m, fl, ecken, uv in o["F"]:
            for i in range(1, len(ecken) - 1):
                nach.setdefault(m, []).append((ecken[0], ecken[i], ecken[i + 1], uv[0], uv[i], uv[i + 1]))
        ganz = np.concatenate([o["V"][np.array([q[:3] for q in l])] for l in nach.values()])
        W = np.stack([-ganz[..., 2], ganz[..., 1], ganz[..., 0]], -1)
        N = glatt(W, min(max(o["crease"], 30), 60))
        a = 0
        name = o["name"].split("ac/")[-1]
        for m, l in nach.items():
            b = a + len(l)
            U = np.array([q[3:] for q in l], float)
            U[..., 1] = 1 - U[..., 1]
            aus.append(Stueck(name, W[a:b], N[a:b], U, os.path.join(ordner, o["tex"]) if o["tex"] else None, mats[m][1], mats[m][2], mats[m][0]))
            a = b
    return aus


BILDER = {}


def lies_gl(pfad):
    teile, bilder = lies_glb.lade(pfad)
    for k, b in bilder.items():
        BILDER[pfad + ":" + k] = b.convert("RGB")
    return [Stueck(t["name"], t["V"][t["T"]], t["N"][t["T"]], t["U"][t["T"]], pfad + ":" + t["bild"] if t["bild"] else None, t["farbe"][:3], t["alpha"], str(t["stoff"])) for t in teile]


def bild(name):
    if name not in BILDER:
        BILDER[name] = Image.open(name).convert("RGB")
    return BILDER[name]


def grau(b):
    return b.convert("L").convert("RGB")


def hellstes(dateien, groesse):
    """Mehrere Lackierungen derselben Vorlage: das jeweils hellste Pixel ist blankes Weiss ohne Schriftzug"""
    e = None
    for d in dateien:
        q = grau(Image.open(d).convert("RGB")).resize((groesse, groesse), Image.LANCZOS)
        e = q if e is None else ImageChops.lighter(e, q)
    return e


def entlogo(b):
    """Farbige Schriftzuege durch Weiss ersetzen, graue Blechlinien behalten"""
    a = np.asarray(b.convert("RGB")).astype(int)
    bunt = (a.max(2) - a.min(2)) > 28
    bunt = ndimage.binary_dilation(bunt, iterations=5)
    a[bunt] = 250
    return grau(Image.fromarray(a.astype(np.uint8)))


# ---------- Bauteile ----------
class Teil:
    def __init__(s, teil, art=None, seite=0, nr=0, mal="roh", gelenk=None, extra=""):
        s.teil, s.art, s.seite, s.nr, s.mal, s.gelenk, s.extra = teil, art, seite, nr, mal, gelenk, extra


def scharnier(P, senkrecht=False):
    """Gelenk an der Vorderkante einer Klappe, gleiche Achsen wie im Spiel (x = Achse, z = nach hinten)"""
    V = P.reshape(-1, 3)
    k = 1 if senkrecht else 0
    lo, hi = V[:, k].min(), V[:, k].max()
    enden = []
    for a, b in ((lo, lo + (hi - lo) * 0.12), (hi - (hi - lo) * 0.12, hi)):
        q = V[(V[:, k] >= a) & (V[:, k] <= b)]
        v = q[q[:, 2] <= q[:, 2].min() + 0.06 * max(np.ptp(q[:, 2]), 0.05)]
        enden.append(np.array([v[:, 0].mean(), (v[:, 1].min() + v[:, 1].max()) / 2 if not senkrecht else v[:, 1].mean(), v[:, 2].mean()]))
    x = enden[1] - enden[0]
    x /= np.linalg.norm(x)
    y = np.cross([0, 0, 1], x)
    y /= np.linalg.norm(y)
    return np.column_stack([x, y, np.cross(x, y)]), (enden[0] + enden[1]) / 2


EIN = np.eye(3)


# ---------- Lackierung ----------
def schrift(text, hoch=96):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"):
        if os.path.exists(p):
            f = ImageFont.truetype(p, hoch)
            break
    else:
        f = ImageFont.load_default(hoch)
    a, b, c, d = f.getbbox(text)
    i = Image.new("L", (c - a + 4, d - b + 4), 0)
    ImageDraw.Draw(i).text((2 - a, 2 - b), text, fill=255, font=f)
    return np.asarray(i) / 255.0


def lack(cfg, art, P, N, T):
    """T = Grundbild (0..1, grau mit Blechlinien), P/N = Ort und Normale je Pixel -> fertige Farbe"""
    if art == "roh":
        return T
    zier, hell = np.array(cfg["zier"]), np.array(cfg["zier2"])
    weiss = np.array([0.965, 0.97, 0.98])
    lum = T.mean(-1, keepdims=True)
    lum = np.clip(lum / cfg.get("weisspunkt", 0.93), 0, 1) ** cfg.get("gamma", 1)
    F = np.broadcast_to(weiss, T.shape).copy()
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    if cfg.get("leer") and art == "rumpf":   # Werbeschriftzug der Vorlage entfernen
        a = cfg["leer"]
        lum[(z > a[0]) & (z < a[1]) & (y > a[2]) & (y < a[3])] = 1

    def misch(maske, farbe):
        m = np.clip(maske, 0, 1)[..., None]
        F[:] = F * (1 - m) + farbe * m
    k = 40.0  # weiche Kante, rund 2,5 cm
    if art in ("spitze", "cowl"):
        F[:] = zier
        if art == "cowl":
            mz = cfg["cowl_z"]
            misch((z - mz) * k, weiss)
            misch(np.minimum((z - mz + 0.12) * k, (mz + 0.02 - z) * k), hell)
    elif art == "flaeche":
        F[:] = cfg.get("flaechenfarbe", weiss)
    elif art in ("rumpf", "flosse"):
        L, R = cfg["laenge"], cfg["radius"]
        if cfg.get("klein"):
            s = 0.18 * np.sin((z + 2) * 0.55)
            misch(np.minimum((y + 0.42 - s * 0.6 + z * 0.02) * k, (-0.06 + z * 0.035 - y + s * 0.3) * k) * (z < 4.6), zier)
            misch(np.minimum((y + 0.50 - s * 0.6 + z * 0.02) * k, (-0.455 + s * 0.6 - z * 0.02 - y) * k), hell)
            t = (z - 4.75) + 0.55 * (y - 0.2)
            misch(np.minimum(t * k, (y - 0.02) * k), zier)
            misch(np.minimum((t + 0.22) * k, (-0.1 - t) * k) * (y > 0.02), hell)
        else:
            z0 = cfg["bug"] + L * cfg.get("heck", 0.80)
            misch((-0.52 * R - y + 0.18 * R * np.sin((z - cfg["bug"]) / L * 5.0)) * k, np.array([0.72, 0.75, 0.79]))
            t = (z - z0) + 0.62 * y + 0.035 * y * np.abs(y)
            b = R * 0.16
            misch(t * k, zier)
            misch(np.minimum((t + 2.6 * b) * k, (-0.9 * b - t) * k), hell)
            misch(np.minimum((t + 4.2 * b) * k, (-3.4 * b - t) * k), zier)
    if art == "rumpf" and cfg.get("schrift"):
        S, (sz, sy, sh) = cfg["_schrift"], cfg["schrift"][1:]
        sb = sh * S.shape[1] / S.shape[0]
        u = np.where(x < 0, z - sz, sz + sb - z) / sb   # links und rechts lesbar
        v = (sy + sh / 2 - y) / sh
        ok = (u >= 0) & (u < 1) & (v >= 0) & (v < 1) & (np.abs(N[..., 0]) > 0.35)
        m = np.zeros(x.shape)
        m[ok] = ndimage.map_coordinates(S, [v[ok] * S.shape[0] - .5, u[ok] * S.shape[1] - .5], order=1, mode="nearest")
        misch(m, zier)
    F *= lum
    if art == "rumpf" and cfg.get("cockpitglas"):
        a = cfg["cockpitglas"]   # z von, z bis, y von, y bis, Helligkeit
        ok = (z > a[0]) & (z < a[1]) & (y > a[2]) & (y < a[3]) & (T.mean(-1) < a[4])
        F[ok] = (.035, .045, .06)
    return F


def loecher(s, z0, z1, y0, y1, gross=9):
    """Offene Fensterausschnitte im Rumpf finden und mit Glas schliessen"""
    P = s.P
    _, inv = np.unique(np.round(P.reshape(-1, 3), 3), axis=0, return_inverse=True)
    T = inv.reshape(-1, 3)
    ort = np.zeros((inv.max() + 1, 3)); ort[inv.ravel()] = P.reshape(-1, 3)
    kanten = {(a, b) for t in T for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
    weiter = {}
    for a, b in kanten:
        if (b, a) not in kanten:
            weiter[b] = a   # Gegenrichtung: das Glas schliesst die Luecke mit gleicher Aussenseite
    Pn, Nn = [], []
    while weiter:
        a, _ = next(iter(weiter.items()))
        ring = [a]
        while ring[-1] in weiter:
            n = weiter.pop(ring[-1])
            if n == a:
                break
            ring.append(n)
        q = ort[ring]
        m = q.mean(0)
        if len(ring) < 3 or not (q[:, 2].min() > z0 and q[:, 2].max() < z1 and q[:, 1].min() > y0 and q[:, 1].max() < y1 and np.ptp(q, axis=0).max() < gross):
            continue
        for i in range(len(q)):
            t = np.array([m, q[i], q[(i + 1) % len(q)]])
            Pn.append(t)
            f = np.cross(t[1] - t[0], t[2] - t[0]); f /= max(np.linalg.norm(f), 1e-9)
            Nn.append([f] * 3)
    return Stueck("glas", np.array(Pn).reshape(-1, 3, 3), np.array(Nn).reshape(-1, 3, 3), np.zeros((len(Pn), 3, 2)), None, (.03, .045, .06))


def seitenbild(s):
    """Leitwerk ohne brauchbare Bildkoordinaten: gerade von der Seite projizieren"""
    BILDER.setdefault("weiss", Image.new("RGB", (64, 64), (243, 243, 243)))
    U = s.P[..., [2, 1]] * 0.02
    n = np.cross(s.P[:, 1] - s.P[:, 0], s.P[:, 2] - s.P[:, 0])
    kante = np.abs(n[:, 0]) < 0.3 * np.linalg.norm(n, axis=1)   # schmale Kanten von der Seite unsichtbar: Farbe der Mitte
    m = U.mean(1, keepdims=True)
    e = np.array([[-1, -1], [1, -1], [0, 1]]) * 0.001
    U[kante] = m[kante] + e
    return Stueck(s.name, s.P, s.N, U, "weiss", (1, 1, 1))


def beidseitig(s):
    return Stueck(s.name, np.concatenate([s.P, s.P[:, ::-1]]), np.concatenate([s.N, -s.N[:, ::-1]]), np.concatenate([s.U, s.U[:, ::-1]]), s.bild, s.farbe, s.alpha, s.stoff)


# ---------- Atlas ----------
def karten(s, mal, D, cfg):
    """Zerlegt ein Stueck in Texturkarten: Liste (Dreiecke, Ziel-UV in Pixeln)"""
    n = len(s.P)
    if s.bild is None:
        if mal == "roh":
            return None
        c = cfg.get("mitte_y", 0)
        if mal == "flosse":
            v = np.stack([s.P[..., 2], -s.P[..., 1]], -1)
            gruppe = (s.N[..., 0].mean(1) > 0).astype(int)
        else:
            q = s.P if mal != "cowl" else s.P - np.array([np.round(s.P[..., 0].mean(), 2), s.P[..., 1].mean(), 0])
            r = np.median(np.hypot(q[..., 0], q[..., 1] - (c if mal != "cowl" else 0)))
            v = np.stack([s.P[..., 2], -np.arctan2(q[..., 1] - (c if mal != "cowl" else 0), np.abs(q[..., 0])) * r], -1)
            gruppe = (q[..., 0].mean(1) > 0).astype(int)
        U = v * D
    else:
        U = s.U
        if mal == "roh":
            # Inseln im Quellbild: Teile, die dieselbe Stelle benutzen, teilen sich eine Karte
            R = 192
            feld = np.zeros((R, R), bool)
            U = U - np.floor(U.mean(1, keepdims=True))
            lo, hi = np.clip(U.min(1) * R, 0, R - 1).astype(int), np.clip(U.max(1) * R, 0, R - 1).astype(int)
            for a, b in np.unique(np.concatenate([lo, hi], 1).reshape(-1, 2, 2), axis=0):
                feld[a[1]:b[1] + 1, a[0]:b[0] + 1] = True
            feld, _ = ndimage.label(feld, np.ones((3, 3)))
            gruppe = feld[lo[:, 1], lo[:, 0]]
        else:
            _, inv = np.unique(np.round(U.reshape(-1, 2), 4), axis=0, return_inverse=True)
            T = inv.reshape(-1, 3)
            m = T.max() + 1
            _, l = connected_components(coo_matrix((np.ones(2 * n), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), shape=(m, m)), directed=False)
            gruppe = l[T[:, 0]]
        w, h = bild(s.bild).size
        U = U * np.array([w, h])
        fl3 = np.linalg.norm(np.cross(s.P[:, 1] - s.P[:, 0], s.P[:, 2] - s.P[:, 0]), axis=1)
        a, b = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
        fl2 = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
        k = np.ones(gruppe.max() + 1)
        s3, s2 = np.bincount(gruppe, fl3), np.bincount(gruppe, fl2)
        k = D * np.sqrt(s3 / np.maximum(s2, 1e-6))
        k = np.clip(k, 0.02, 1.5)   # nie viel feiner als die Vorlage
        U = U * k[gruppe][:, None, None]
    # lange Karten in Stuecke teilen
    aus = []
    for g in np.unique(gruppe):
        i = np.flatnonzero(gruppe == g)
        stapel = [i]
        while stapel:
            i = stapel.pop()
            lo, hi = U[i].reshape(-1, 2).min(0), U[i].reshape(-1, 2).max(0)
            gr = hi - lo
            ax = int(gr[1] > gr[0])
            if gr[ax] > 430 and len(i) > 1:
                c = U[i, :, ax].mean(1)
                mi = (c.min() + c.max()) / 2
                if (c <= mi).any() and (c > mi).any():
                    stapel += [i[c <= mi], i[c > mi]]
                    continue
            if gr.max() > 1000:
                U[i] *= 1000 / gr.max()
                lo = U[i].reshape(-1, 2).min(0)
            aus.append((i, U[i] - lo))
    return aus


GEWICHT = {"rumpf": 1.35, "flosse": 1.0, "cowl": 1.0, "spitze": 0.7, "flaeche": 0.62, "roh": 0.7}


def packe(liste, D, cfg, seiten):
    alles, farben, roh = [], {}, {}
    for k, (s, t) in enumerate(liste):
        if t.extra:
            continue
        if t.mal == "roh" and s.bild:
            roh.setdefault(s.bild, []).append(k)
            continue
        g = GEWICHT[t.mal] * (1.7 if t.art in ("rad", "hauptrad", "bugrad", "fan") else 1)
        ks = karten(s, t.mal, D * g, cfg)
        if ks is None:
            f = tuple(np.round(s.farbe, 2))
            farben.setdefault(f, []).append(k)
        else:
            alles += [([(k, i, u)], u.reshape(-1, 2).max(0)) for i, u in ks]
    for b, ks in roh.items():
        S = Stueck("", *(np.concatenate([getattr(liste[k][0], q) for k in ks]) for q in "PNU"), b, None)
        von = np.concatenate([np.full(len(liste[k][0].P), k) for k in ks])
        nr = np.concatenate([np.arange(len(liste[k][0].P)) for k in ks])
        for i, u in karten(S, "roh", D * GEWICHT["roh"], cfg):
            alles.append(([(k, nr[i[von[i] == k]], u[von[i] == k]) for k in np.unique(von[i])], u.reshape(-1, 2).max(0)))
    p = rectpack.newPacker(rotation=False, sort_algo=rectpack.SORT_LSIDE, pack_algo=rectpack.SkylineBlWm)
    for r, (_, g) in enumerate(alles):
        w, h = np.ceil(g).astype(int) + 5
        p.add_rect(int(w), int(h), r)
    for f in farben:
        p.add_rect(6, 6, ("f", f))
    for _ in range(seiten):
        p.add_bin(SEITE, SEITE)
    p.pack()
    orte = {q[5]: (q[0], q[1], q[2]) for q in p.rect_list()}
    if len(orte) < len(alles) + len(farben):
        return None
    return alles, farben, orte


def backe(liste, cfg, seiten):
    lo, hi, gut = 3.0, 160.0, None
    for _ in range(9):
        D = math.sqrt(lo * hi)
        r = packe(liste, D, cfg, seiten)
        if r:
            lo, gut, Dg = D, r, D
        else:
            hi = D
    if gut is None:
        raise SystemExit("Texturen passen nicht auf die Seiten")
    alles, farben, orte = gut
    if cfg.get("_schrift") is not None:
        S = cfg["_schrift"]
        cfg["_schrift"] = ndimage.gaussian_filter(np.pad(S, 6), 0.42 * S.shape[0] / cfg["schrift"][3] / (Dg * GEWICHT["rumpf"]))
    B = np.full((seiten, SEITE, SEITE, 3), 0.5)
    voll = np.zeros((seiten, SEITE, SEITE), bool)
    ort = np.zeros((seiten, SEITE, SEITE, 3), np.float32)
    normal = np.zeros((seiten, SEITE, SEITE, 3), np.float32)
    istrumpf = np.zeros((seiten, SEITE, SEITE), bool)
    ziel = {k: (np.zeros(len(s.P), int), np.zeros((len(s.P), 3, 2))) for k, (s, t) in enumerate(liste)}
    for f, ks in farben.items():
        b, x, y = orte[("f", f)]
        B[b, y:y + 6, x:x + 6] = f
        voll[b, y:y + 6, x:x + 6] = True
        for k in ks:
            ziel[k][0][:] = b
            ziel[k][1][:] = (x + 3, y + 3)
    nach = {}
    for r, (l, _) in enumerate(alles):
        b, x, y = orte[r]
        for k, i, u in l:
            u = u + np.array([x + 2.5, y + 2.5])
            ziel[k][0][i], ziel[k][1][i] = b, u
            nach.setdefault(k, []).append((b, i, u))
    for k, l in nach.items():
        s, t = liste[k]
        quelle = None
        if s.bild:
            # Vorlage auf passende Groesse verkleinern (saubere Kanten)
            q = bild(s.bild)
            w, h = q.size
            i, u = l[0][1], l[0][2]
            a, c = s.U[i] * [w, h], u
            verh = np.linalg.norm(np.ptp(a.reshape(-1, 2), axis=0)) / max(np.linalg.norm(np.ptp(c.reshape(-1, 2), axis=0)), 1e-6)
            st = max(int(verh + 0.35), 1)
            schl = (s.bild, st)
            if schl not in KLEIN:
                KLEIN[schl] = np.asarray(q.resize((max(w // st, 1), max(h // st, 1)), Image.BOX) if st > 1 else q) / 255.0
            quelle = KLEIN[schl]
        for b, idx, u in l:
            for j, d in zip(idx, u):
                x0, y0 = np.floor(d.min(0) - 1).astype(int)
                x1, y1 = np.ceil(d.max(0) + 1).astype(int)
                x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, SEITE), min(y1, SEITE)
                e1, e2 = d[1] - d[0], d[2] - d[0]
                det = e1[0] * e2[1] - e1[1] * e2[0]
                if abs(det) < 1e-9 or x1 <= x0 or y1 <= y0:
                    continue
                X, Y = np.meshgrid(np.arange(x0, x1) + .5 - d[0, 0], np.arange(y0, y1) + .5 - d[0, 1])
                w1 = (X * e2[1] - Y * e2[0]) / det
                w2 = (Y * e1[0] - X * e1[1]) / det
                w0 = 1 - w1 - w2
                lx = max(np.linalg.norm(e1), np.linalg.norm(e2), np.linalg.norm(d[2] - d[1]))
                eps = min(0.75 * lx / abs(det), 1.5)
                drin = (w0 >= -eps) & (w1 >= -eps) & (w2 >= -eps)
                exakt = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
                Y, X = np.nonzero(drin & (exakt | ~voll[b, y0:y1, x0:x1]))
                if not len(X):
                    continue
                W = np.stack([w0[Y, X], w1[Y, X], w2[Y, X]], -1)
                if quelle is not None:
                    uv = W @ s.U[j]
                    T = probe(quelle, uv)
                else:
                    T = np.broadcast_to(np.array(s.farbe), (len(X), 3)) if t.mal == "roh" else np.full((len(X), 3), 0.95)
                P, N = W @ s.P[j], W @ s.N[j]
                B[b, Y + y0, X + x0] = lack(cfg, t.mal, P, N, T)
                g = exakt[Y, X]
                voll[b, Y[g] + y0, X[g] + x0] = True
                ort[b, Y + y0, X + x0] = P
                normal[b, Y + y0, X + x0] = N
                istrumpf[b, Y + y0, X + x0] = t.mal == "rumpf"
    for b in range(seiten):
        i = ndimage.distance_transform_edt(~voll[b], return_distances=False, return_indices=True)
        B[b] = B[b][i[0], i[1]] * 1.0
    return B, ziel, Dg, (ort, normal, istrumpf & voll)


KLEIN = {}


def probe(q, uv):
    h, w = q.shape[:2]
    x, y = uv[:, 0] % 1 * w - .5, uv[:, 1] % 1 * h - .5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    a, b, c, d = x0 % w, (x0 + 1) % w, y0 % h, (y0 + 1) % h
    return (q[c, a] * (1 - fx) + q[c, b] * fx) * (1 - fy) + (q[d, a] * (1 - fx) + q[d, b] * fx) * fy


def fensterband(B, info, band):
    """Dunkle Kabinenfenster im Bild suchen -> kleine Glasflaechen, die nachts leuchten"""
    ort, nor, r = info
    m = r & (B.mean(-1) < 0.52) & (ort[..., 1] > band[0]) & (ort[..., 1] < band[1]) & (ort[..., 2] > band[2]) & (ort[..., 2] < band[3]) & (np.abs(nor[..., 0]) > 0.6)
    P, N = ort[m], nor[m]
    aus = []
    for seite in (-1, 1):
        w = np.sign(P[:, 0]) == seite
        p, n = P[w], N[w]
        o = np.argsort(p[:, 2])
        p, n = p[o], n[o]
        if not len(p):
            continue
        for g in np.split(np.arange(len(p)), np.flatnonzero(np.diff(p[:, 2]) > 0.12) + 1):
            q = p[g]
            gz, gy = np.ptp(q[:, 2]), np.ptp(q[:, 1])
            if len(g) < 5 or not (0.08 < gz < 0.42 and 0.12 < gy < 0.55):
                continue
            aus.append((q.mean(0), n[g].mean(0) / np.linalg.norm(n[g].mean(0)), max(gz * 0.94, .2), max(gy * 0.94, .27), seite))
    return aus


def scheiben(liste):
    P, N = [], []
    for c, n, gz, gy, seite in liste:
        h = np.cross(n, [0, 0, 1.0]) * -seite
        h /= np.linalg.norm(h)
        if h[1] < 0:
            h = -h
        z = np.array([0, 0, 1.0])
        ring = []
        for i in range(8):
            w = (i + .5) / 8 * 2 * math.pi
            a, b = math.cos(w), math.sin(w)
            a, b = np.sign(a) * abs(a) ** .55, np.sign(b) * abs(b) ** .55
            ring.append(c + n * 0.014 + z * a * gz / 2 + h * b * gy / 2)
        for i in range(1, 7):
            t = np.array([ring[0], ring[i], ring[i + 1]])
            if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), n) < 0:
                t = t[::-1]
            P.append(t)
            N.append(np.array([n, n, n]))
    return Stueck("fenster", np.array(P), np.array(N), np.zeros((len(P), 3, 2)), None, (0.03, 0.045, 0.06))


# ---------- Schreiben ----------
def vereinfache(P, T, fehler, anteil):
    z = np.zeros(T.size, np.uint32)
    k = mo.simplify(z, T.ravel().astype(np.uint32), P.astype(np.float32), target_index_count=int(T.size * anteil) // 3 * 3, target_error=fehler, options=mo.SIMPLIFY_ERROR_ABSOLUTE)
    return z[:k].reshape(-1, 3)


def gekippt(P, N, T):
    """Zahl der Dreiecke, deren Flaeche gegen ihre Normalen zeigt"""
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    return int(((f * N[T].sum(1)).sum(1) < 0).sum())


def ebenen(a, art):
    """Unterschiede bilden und Bytes sortieren, damit zstd gut packt"""
    a = a.astype(np.int64)
    d = np.diff(np.concatenate([np.zeros((1, a.shape[1]), np.int64), a]), axis=0)
    if art == 2:
        d = d & 0xFFFF
        d = np.where(d < 32768, d * 2, (65535 - d) * 2 + 1)
        return b"".join(((d[:, i] >> s) & 255).astype(np.uint8).tobytes() for i in range(a.shape[1]) for s in (0, 8))
    return b"".join((d[:, i] & 255).astype(np.uint8).tobytes() for i in range(a.shape[1]))


def schreibe(kennung, cfg, liste, B, ziel, vorschau):
    ordner = os.path.join(ZIEL, kennung)
    os.makedirs(ordner, exist_ok=True)
    for f in glob.glob(ordner + "/*.luau"):
        os.remove(f)
    gruppen = {}
    for k, (s, t) in enumerate(liste):
        seiten, uv = ziel[k]
        for b in ([-1] if t.extra else np.unique(seiten)):
            m = np.ones(len(s.P), bool) if t.extra else seiten == b
            schl = (t.teil, t.art or "", t.seite, t.nr, int(b), t.extra)
            g = gruppen.setdefault(schl, dict(P=[], N=[], U=[], gelenk=t.gelenk, farbe=s.farbe, t=t))
            if g["gelenk"] is None and t.gelenk is not None:
                g["gelenk"] = t.gelenk
            g["P"].append(s.P[m]); g["N"].append(s.N[m]); g["U"].append(uv[m] / SEITE)
    blob, kopf, vor, summe = b"", [], [], [0, 0]
    for (teil, art, seite, nr, b, extra), g in gruppen.items():
        P, N, U = (np.concatenate(g[q]).reshape(-1, w) for q, w in (("P", 3), ("N", 3), ("U", 2)))
        R, o = g["gelenk"] if g["gelenk"] is not None else (EIN, np.zeros(3))
        # Normalen, die gegen die Flaeche zeigen, durch die Flaechennormale ersetzen
        D3, N3 = P.reshape(-1, 3, 3), N.reshape(-1, 3, 3).copy()
        fl = np.cross(D3[:, 1] - D3[:, 0], D3[:, 2] - D3[:, 0])
        falsch = (fl * N3.sum(1)).sum(1) < 0
        N3[falsch] = (fl / np.maximum(np.linalg.norm(fl, axis=1, keepdims=True), 1e-12))[falsch][:, None]
        N = N3.reshape(-1, 3)
        Pl, Nl = (P - o) @ R, N @ R
        ecke = np.concatenate([np.round(Pl, 4), np.round(Nl, 2), np.round(U * SEITE * 4)], 1)
        _, erst, inv = np.unique(ecke, axis=0, return_index=True, return_inverse=True)
        T = inv.reshape(-1, 3)
        T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
        Pl, Nl, U = Pl[erst], Nl[erst], U[erst]
        fein = cfg.get("fein", 0.006)
        T0 = vereinfache(Pl, T, fein, 0.15)
        T1 = vereinfache(Pl, T0, cfg.get("grob", 0.05) if cfg["laenge"] > 12 else 0.012, 0.12)
        if len(T0) == 0:
            continue
        if len(T1) == 0 or (art == "fan" and len(T0) < 900) or gekippt(Pl, Nl, T1) > max(len(T1) * 0.08, 4):
            T1 = T0
        # Ecken nach erstem Gebrauch ordnen
        neu = np.full(len(Pl), -1)
        folge = T0.ravel()[np.sort(np.unique(T0.ravel(), return_index=True)[1])]
        neu[folge] = np.arange(len(folge))
        Pl, Nl, U, T0, T1 = Pl[folge], Nl[folge], U[folge], neu[T0], neu[T1]
        lo, hi = Pl.min(0), Pl.max(0)
        gr = np.maximum(hi - lo, 1e-4)
        qP = np.round((Pl - lo) / gr * 65535)
        qN = np.round(Nl * 127)
        qU = np.round(np.clip(U, 0, 1) * 65535)
        d = ebenen(qP, 2) + ebenen(qN, 1) + ebenen(qU, 2) + ebenen(T0, 2) + ebenen(T1, 2)
        t = g["t"]
        if b >= 0:   # mittlere Farbe als Ersatz, falls Bilder gesperrt sind
            q = np.clip((U * SEITE).astype(int), 0, SEITE - 1)
            g["farbe"] = np.median(B[b][q[:, 1], q[:, 0]], axis=0)
        kopf.append("\t{ %s, %s, %d, %d, %d, %s, { %s }, { %s }, { %s }, %d, %d, %d, { %s } }," % (
            json.dumps(teil), json.dumps(art), seite, nr, b, json.dumps(extra),
            ", ".join("%.4f" % q for q in np.r_[o, R.T.ravel()]), ", ".join("%.5f" % q for q in lo), ", ".join("%.5f" % q for q in gr),
            len(Pl), len(T0), len(T1), ", ".join("%.3f" % q for q in np.asarray(g["farbe"])[:3])))
        blob += d
        summe[0] += len(T0); summe[1] += len(T1)
        W, M = Pl @ R.T + o, Nl @ R.T
        if art == "rad":
            W = W + np.array(cfg["bein"][seite])
            print(kennung, "Rad", seite, nr, W.min(0).round(2), W.max(0).round(2))
        for st, TT in ((0, T0), (1, T1)):
            vor.append(dict(st=st, v=W.round(4).ravel().tolist(), n=M.round(3).ravel().tolist(), u=U.round(5).ravel().tolist(), t=TT.ravel().tolist(), bild=("s%d.png" % b) if b >= 0 else None,
                            farbe=[1, 1, 1] if b >= 0 else [float(q) for q in g["farbe"]][:3], alpha=0.35 if extra == "glas" else 1, name="%s/%s/%d/%d" % (teil, art, seite, nr)))
    zc = zstandard.ZstdCompressor(level=22)
    pakete = {"N": zc.compress(blob)}
    for b in range(len(B)):
        i = Image.fromarray((np.clip(B[b], 0, 1) * 255).round().astype(np.uint8))
        p = i.quantize(192, method=Image.MEDIANCUT, dither=Image.NONE)
        pal = (p.getpalette() + [0] * 768)[:768]
        a = np.asarray(p)
        # Palette nach Helligkeit ordnen, kleine Zahlenunterschiede packen besser
        o = np.argsort(np.array(pal).reshape(-1, 3).sum(1), kind="stable")
        r = np.empty(256, np.uint8); r[o] = np.arange(256)
        a = r[a]
        pal = np.array(pal, np.uint8).reshape(-1, 3)[o]
        pakete["S%d" % b] = zc.compress(pal.tobytes() + a.tobytes())
        if vorschau:
            Image.fromarray(pal[a]).save(os.path.join(vorschau, "s%d.png" % b))
    groesse = 0
    for n, d in pakete.items():
        t = base64.b64encode(d).decode()
        groesse += len(t)
        for i in range(0, len(t), 180000):
            with open(os.path.join(ordner, "%s_%d.luau" % (n, i // 180000 + 1)), "w") as f:
                f.write('return "' + t[i:i + 180000] + '"\n')
    lichter = "".join("\t\t{ %s, %d, %d, { %s }, { %s }, { %s } },\n" % (json.dumps(l[0]), l[1], l[2], ", ".join("%.3f" % q for q in l[3]), ", ".join("%.2f" % q for q in l[4]), ", ".join("%.2f" % q for q in l[5])) for l in cfg["lichter"])
    with open(os.path.join(ordner, "init.luau"), "w") as f:
        f.write("-- Erzeugt von Werkzeuge/flugzeuge_bauen.py. Quelle und Lizenz (GPL-2): siehe LIZENZEN.md\n")
        f.write("-- Netz: Bauteil, Art, Seite, Nummer, Bildseite, Besonderheit, Gelenk (Ort + 3 Achsen), kleinste Ecke, Groesse, Ecken, Dreiecke fein, Dreiecke grob, Farbe\n")
        f.write("return {\n\tseiten = %d,\n\tfahrwerk = %s,\n\tlichter = {\n%s\t},\n\tnetze = {\n%s\n\t},\n}\n" % (len(B), "true" if cfg["fahrwerk"] else "false", lichter, "\n".join("\t" + k for k in kopf)))
    if vorschau:
        json.dump(vor, open(os.path.join(vorschau, "m.json"), "w"))
    return len(kopf), summe, groesse


def baue(kennung, vorschau, quellen):
    import flugzeug_quellen as fq
    cfg, liste, seiten = fq.HOLE[kennung](sys.modules[__name__], quellen)
    if cfg.get("schrift"):
        cfg["_schrift"] = schrift(cfg["schrift"][0])
    alle = np.concatenate([s.P.reshape(-1, 3) for s, t in liste])
    print(kennung, "Masse", alle.min(0).round(2), alle.max(0).round(2), "Dreiecke roh", sum(len(s.P) for s, _ in liste), flush=True)
    B, ziel, D, info = backe(liste, cfg, seiten)
    if cfg.get("fensterband"):
        f = fensterband(B, info, cfg["fensterband"])
        print(kennung, "Fenster gefunden:", len(f))
        if f:
            liste.append((scheiben(f), Teil("Rumpf", "fenster", extra="fenster")))
            ziel[len(liste) - 1] = (None, np.zeros((len(liste[-1][0].P), 3, 2)))
    n, summe, gr = schreibe(kennung, cfg, liste, B, ziel, vorschau)
    print(kennung, "Netze", n, "Dreiecke", summe, "Bildpunkte je Meter %.0f" % D, "Groesse %.0f KB" % (gr / 1000))


if __name__ == "__main__":
    sys.path.insert(0, HIER)
    quellen, vor = sys.argv[1], sys.argv[2]
    for k in sys.argv[3:] or ["C172", "ATR72", "B738", "A20N", "A359", "B748F"]:
        v = os.path.join(vor, k)
        os.makedirs(v, exist_ok=True)
        baue(k, v, quellen)

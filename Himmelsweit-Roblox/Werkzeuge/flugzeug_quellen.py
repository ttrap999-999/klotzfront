"""Bauanleitung je Flugzeug: welche Datei, welches Einzelteil wohin, welche Lackierung."""
import glob, os
import numpy as np

SILBER, DUNKEL, GLAS = (0.62, 0.63, 0.65), (0.10, 0.105, 0.11), (0.03, 0.045, 0.06)


def schiebe(s, dx, dy, dz):
    s.P = s.P + np.array([dx, dy, dz])
    return s


def seiten(s, grenze):
    """Teilt ein Stueck in links, Mitte, rechts"""
    x = s.P[..., 0].mean(1)
    for seite, m in ((-1, x < -grenze), (0, np.abs(x) <= grenze), (1, x > grenze)):
        if m.any():
            yield seite, s.nur(m)


def fertig(B, cfg, liste):
    """Gelenke der Klappen und Ruder gemeinsam bestimmen, Lichter setzen"""
    gruppen = {}
    liste = [(s, t) for s, t in liste if len(s.P)]
    for s, t in liste:
        if t.art in ("querruder", "klappe", "stoer", "hoehenruder", "seitenruder", "fan", "propeller", "rad", "bugrad", "hauptrad"):
            gruppen.setdefault((t.teil, t.art, t.seite, t.nr), []).append((s, t))
    beine = {}
    for (teil, art, seite, nr), g in sorted(gruppen.items(), key=lambda q: q[0][1] == "rad"):
        P = np.concatenate([s.P for s, t in g])
        V = P.reshape(-1, 3)
        mitte = (V.min(0) + V.max(0)) / 2
        if art in ("fan", "propeller"):
            m = cfg["motoren"][nr - 1]
            ge = (np.eye(3), np.array([m[0], m[1], mitte[2]]))
        elif art in ("bugrad", "hauptrad"):
            ge = (np.eye(3), np.array(cfg["bein"][seite]))
            beine[(art, seite)] = ge
        elif art == "rad":
            ge = (np.eye(3), mitte)
        else:
            ge = B.scharnier(P, art == "seitenruder")
        for s, t in g:
            t.gelenk = ge
    # Raeder haengen am Bein: Ort im Beinraum
    cfg["raeder"] = True
    for s, t in liste:
        if t.art == "rad":
            b = beine[("bugrad", 0) if t.seite == 0 else ("hauptrad", t.seite)][1]
            s.P = s.P - b
            t.gelenk = (np.eye(3), t.gelenk[1] - b)
    F = {k: np.concatenate([s.P.reshape(-1, 3) for s, t in liste if t.teil == k and t.art is None]) for k in ("FluegelL", "FluegelR", "Leitwerk", "Rumpf")}
    li = []
    g = float(np.clip(cfg["laenge"] / 38, 0.4, 1.3))
    for k, seite, farbe in (("FluegelL", -1, (1, .03, .02)), ("FluegelR", 1, (.02, 1, .2))):
        V = F[k]
        x = np.abs(V[:, 0])
        q = V[x > x.max() - 0.03 * x.max()]
        v = q[np.argmin(q[:, 2])]
        h = q[np.argmax(q[:, 2])]
        li.append((k, 1, seite, v + [0, 0, 0.02], (.2 * g, .09 * g, .14 * g), farbe))
        li.append((k, 2, seite, h, (.12 * g, .08 * g, .1 * g), (1, 1, 1)))
        breit = 1.6 if cfg["laenge"] > 12 else 2.4
        while not ((x > cfg["radius"] + 0.35) & (x < cfg["radius"] + breit)).any():
            breit += 0.5
        q = V[(x > cfg["radius"] + 0.35) & (x < cfg["radius"] + breit)]
        v = q[np.argmin(q[:, 2])]
        li.append((k, 3, seite, v + [0, 0, 0.03], (.36 * g, .13 * g, .1 * g), (1, .97, .86)))
    V = F["Rumpf"]
    q = V[(np.abs(V[:, 0]) < cfg["radius"] * 0.35) & (np.abs(V[:, 2] + 1) < 3)]
    if cfg["laenge"] > 12:   # kleine Flugzeuge haben nur das Blinklicht am Leitwerk
        li.append(("Rumpf", 4, 1, np.array([0, q[:, 1].max() + 0.03, -1.0]), (.16 * g, .12 * g, .2 * g), (1, .05, .03)))
    V = np.concatenate([F["Leitwerk"]])
    v = V[np.argmax(V[:, 1])]
    li.append(("Leitwerk", 4, 0, v + [0, 0.03, 0], (.1 * g, .1 * g, .2 * g), (1, .05, .03)))
    cfg["lichter"] = li
    return cfg, liste


def schnitt_fluegel(s, grenze, T, mal):
    """Durchgehender Fluegel: aussen gehoert er zum Fluegel, in der Mitte zum Rumpf"""
    for seite, q in seiten(s, grenze):
        yield q, T("Rumpf" if seite == 0 else ("FluegelL" if seite < 0 else "FluegelR"), mal=mal)


# ------------------------------------------------------------------ Cessna 172P
def c172(B, Q):
    T, O = B.Teil, Q + "/c172p-team/c172p/Models"
    cfg = dict(laenge=8.28, radius=0.53, bug=-2.24, zier=(.62, .05, .07), zier2=(.10, .12, .20), klein=True, fahrwerk=True, fein=0.002, mitte_y=-0.05,
               motoren=[(0, 0.10, -1.9)], bein={0: (0, -0.62, -1.15), -1: (-0.45, -0.60, 0.5), 1: (0.45, -0.60, 0.5)}, weisspunkt=0.93, gamma=0.6)
    for n in ("fuselage", "wing", "tail"):
        l = [O + "/%s.png" % n] + [f for f in glob.glob(O + "/Liveries/*/*%s*.png" % n) if "normal" not in f and "light" not in f]
        B.BILDER["c172:" + n] = B.hellstes(l, 2048)
    L = []
    weg = ("hotspots", "interior/", "tiedowns", "Prop", "BeaconOffX", "courtesy", "landinglight", "taxilight", "Plugs", "/handle", "hole", "_interior", "charniere", "compartment", "cable", "OilCap", "fuelport", "radi")
    for s in B.lies_ac(O + "/c172-common.ac", O):
        n = s.name
        if any(w in n for w in weg) and n not in ("prop/Propeller", "prop/Spinner"):
            continue
        schiebe(s, 0, 0.15, -0.1)
        roh = s.bild
        for k in ("fuselage", "wing", "tail"):
            if s.bild and s.bild.endswith("/%s.png" % k):
                s.bild = "c172:" + k
        if n.startswith("transperant/"):
            s.bild, s.farbe = None, (.55, .62, .66)
            L.append((s, T("Rumpf", extra="glas")))
        elif n in ("prop/Propeller", "prop/Spinner"):
            s.bild = roh
            L.append((s, T("Motor1", "propeller", nr=1)))
        elif "cowling" in n or "Exhaust" in n:
            s.bild = s.bild if "cowling" in n else roh
            L.append((s, T("Motor1", mal="rumpf" if "cowling" in n else "roh")))
        elif "fairing1" in n or any(k in n for k in ("NoseWheelStrut", "TopLink", "BottomLink", "Axle")):
            s.bild = s.bild if "fairing" in n else roh
            L.append((s, T("Fahrwerk", "bugrad", mal="flaeche" if "fairing" in n else "roh")))
        elif "NoseWheel" in n:
            s.bild = roh
            L.append((s, T("Fahrwerk", "rad", nr=1)))
        elif n.endswith(("LeftWheel", "RightWheel")):
            s.bild = roh
            L.append((s, T("Fahrwerk", "rad", seite=-1 if "Left" in n else 1, nr=1)))
        elif any(k in n for k in ("fairing2", "fairing3", "WheelStrut", "WheelBrake")):
            s.bild = s.bild if "fairing" in n else roh
            L.append((s, T("Fahrwerk", "hauptrad", seite=-1 if ("Left" in n or "fairing2" in n) else 1, mal="flaeche" if "fairing" in n else "roh")))
        elif n.startswith("rudder/"):
            L.append((s, T("Leitwerk", "seitenruder", nr=1, mal="flosse")))
        elif "elevator" in n:
            for seite, q in seiten(s, 0.0):
                L.append((q, T("Leitwerk", "hoehenruder", seite=seite, nr=1, mal="flaeche")))
        elif n.startswith("vstab/hstab"):
            L.append((s, T("Leitwerk", mal="flaeche")))
        elif n.startswith("vstab/") or n.startswith("antennas/Antenna_VOR") or n == "BeaconOff":
            L.append((s, T("Leitwerk", mal="flosse" if "vstab." in n else "roh")))
        elif n.endswith("/flaps"):
            for seite, q in seiten(s, 0.0):
                L.append((q, T("FluegelL" if seite < 0 else "FluegelR", "klappe", seite=seite, nr=1, mal="flaeche")))
        elif "aileron" in n:
            seite = -1 if "left" in n else 1
            L.append((s, T("FluegelL" if seite < 0 else "FluegelR", "querruder", seite=seite, nr=1, mal="flaeche")))
        elif n.startswith("wing/"):
            L += list(schnitt_fluegel(s, 0.53, T, "flaeche"))
        else:
            # der Rumpf enthaelt auch die Fluegelstreben
            for seite, q in seiten(s, 0.62):
                L.append((q, T("Rumpf" if seite == 0 else ("FluegelL" if seite < 0 else "FluegelR"), mal="rumpf")))
    return (*fertig(B, cfg, L), 2)


# ------------------------------------------------------------------ ATR 72-500
def atr(B, Q):
    T, O = B.Teil, Q + "/fgmembers/atr-72-500/Models"
    B.BILDER["atr"] = B.hellstes([O + "/%s.png" % k for k in ("EXK", "NZM", "FDX", "PLX", "Liveries/DLA", "Liveries/AFR", "Liveries/FIN", "Liveries/ISR")], 2048)
    cfg = dict(laenge=27.17, radius=1.36, bug=-11.85, zier=(.02, .35, .33), zier2=(.95, .62, .10), fahrwerk=True, heck=0.80, mitte_y=0.0, cowl_z=-99,
               schrift=("HIMMELSWEIT", -8.3, 0.93, 0.42), motoren=[(-3.86, 1.14, 0), (3.86, 1.14, 0)],
               bein={0: (0, -1.0, -10.05), -1: (-1.35, -1.25, 0.85), 1: (1.35, -1.25, 0.85)}, weisspunkt=0.98)
    L = []
    for s in B.lies_ac(O + "/ATR-72-500.ac", O):
        n = s.name.split("/")[-1]
        schiebe(s, 0, 1.75, 1.75)
        roh = s.bild
        if s.bild and s.bild.endswith("EXK.png"):
            s.bild = "atr"
        seite = -1 if n.endswith("L") else 1
        if n in ("CargoDoorInt", "LeftPAXDoorInt", "RightPAXDoorInt", "StairHandles", "Stairs", "NoWindows", "MainGearWells", "NoseGearWell") or "Door" in n and n.endswith("Int"):
            continue
        if n == "Windows":
            s.farbe = GLAS
            L.append((s, T("Rumpf", "fenster", extra="fenster")))
        elif n == "CockpitWindows":
            s.farbe = GLAS
            L.append((s, T("Rumpf", extra="scheibe")))
        elif n.startswith("GearN") and "Door" not in n:
            schiebe(s, 0, -0.18, 0)
            if s.bild is None:
                s.farbe = SILBER if "Strut" in n else DUNKEL
            L.append((s, T("Fahrwerk", "rad", nr=1) if n in ("GearNBearing", "GearNTires") else T("Fahrwerk", "bugrad")))
        elif n.startswith(("GearL", "GearR")) and "Door" not in n:
            seite = -1 if n.startswith("GearL") else 1
            if s.bild is None:
                s.farbe = SILBER
            L.append((s, T("Fahrwerk", "rad", seite=seite, nr=1) if n[5:] in ("Bearing", "Tires") else T("Fahrwerk", "hauptrad", seite=seite)))
        elif n.startswith("GearLDoor") or n.startswith("GearRDoor"):
            if s.bild:
                L.append((s, T("Rumpf", mal="rumpf")))
        elif n.startswith("Elevator"):
            L.append((s, T("Leitwerk", "hoehenruder", seite=seite, nr=1, mal="flaeche")))
        elif n == "Rudder":
            L.append((s, T("Leitwerk", "seitenruder", nr=1, mal="flosse")))
        elif n == "Hstabs":
            L.append((s, T("Leitwerk", mal="flaeche")))
        elif n == "Vstab":
            L.append((s, T("Leitwerk", mal="flosse")))
        elif n.startswith("Aileron"):
            L.append((s, T("FluegelL" if seite < 0 else "FluegelR", "querruder", seite=seite, nr=1, mal="flaeche")))
        elif n.startswith("Flap"):
            seite = -1 if n[4] == "L" else 1
            L.append((s, T("FluegelL" if seite < 0 else "FluegelR", "klappe", seite=seite, nr=int(n[5]), mal="flaeche")))
        elif s.name.startswith("Wings/"):
            L += list(schnitt_fluegel(s, 1.3, T, "flaeche"))
        else:
            L.append((s, T("Rumpf", mal="rumpf" if s.bild else "roh")))
    for i, x in enumerate((-3.86, 3.86)):
        for s in B.lies_ac(O + "/ATR-72-500-engine.ac", O):
            n = s.name
            schiebe(s, x, 1.14, -4.827 + 1.75)
            if n in ("PropBlades6", "PropCone"):
                if n == "PropCone":
                    s.farbe = SILBER
                L.append((s, T("Motor%d" % (i + 1), "propeller", nr=i + 1, seite=-1 if x < 0 else 1)))
            elif n in ("Nacelle", "Rear"):
                if s.bild:
                    s.bild = "atr"
                L.append((s, T("Motor%d" % (i + 1), mal="flaeche" if s.bild else "roh")))
    return (*fertig(B, cfg, L), 2)


# ------------------------------------------------------------------ Airbus A320neo (CFM LEAP-1A)
def a320(B, Q):
    T, O = B.Teil, Q + "/legoboyvdlp/a320-family/Models"
    B.BILDER["a320"] = B.hellstes(glob.glob(O + "/Liveries/*/4k/*-fuselage.png"), 4096)
    B.BILDER["leap"] = B.grau(B.bild(O + "/Liveries/CFM-NEO/2k/CFM-LEAP-white.png"))
    cfg = dict(fein=0.012, grob=0.1, laenge=37.57, radius=1.98, bug=-16.55, zier=(.0, .22, .50), zier2=(.96, .66, .08), fahrwerk=True, heck=0.815, mitte_y=0.0, cowl_z=-99, flaechenfarbe=np.array([.80, .82, .85]),
               schrift=("HIMMELSWEIT", -11.2, 1.30, 0.62), motoren=[(-5.63, -2.33, 0), (5.63, -2.33, 0)],
               bein={0: (0, -1.5, -11.5), -1: (-3.75, -1.2, 0.6), 1: (3.75, -1.2, 0.6)}, fensterband=(0.15, 1.0, -11.0, 13.0))
    L = []
    weg = (".Inner", "Placards", "Static", "Actuator", "Cargo1.", "Hinge", "Rat", "ULD", "navglass", "AOA", "Cables", "NurbsPath", "WingtipFence", "FittingPanel", "Cargo2.", "Cargo3.", "LightWing", "FlapMechanism")
    for s in B.lies_ac(O + "/Fuselage/res/A320-216.ac", O + "/Fuselage/res"):
        n = s.name.split("/")[-1]
        if any(w in s.name for w in weg):
            continue
        schiebe(s, 0, 0, 2.25)
        if s.bild and s.bild.endswith("Fuse-Main.png"):
            s.bild = "a320"
        if s.bild and s.bild.endswith("Static-Elements.png"):
            continue
        r = -1 if s.P[..., 0].mean() < 0 else 1
        fl = "FluegelL" if r < 0 else "FluegelR"
        if n.startswith("NLG") and "Door" not in n:
            L.append((s, T("Fahrwerk", "rad", nr=1) if n == "NLGWheels" else T("Fahrwerk", "bugrad")))
        elif n.startswith(("MLG", "SideStay")) and not n.startswith("MLGGearDoor"):
            L.append((s, T("Fahrwerk", "rad", seite=r, nr=1) if n.startswith("MLGWheels") else T("Fahrwerk", "hauptrad", seite=r, mal="flaeche" if s.bild == "a320" else "roh")))
        elif n.startswith("Aileron"):
            L.append((s, T(fl, "querruder", seite=r, nr=1, mal="flaeche")))
        elif n.startswith("Flap"):
            L.append((s, T(fl, "klappe", seite=r, nr=int(n[-1]), mal="flaeche")))
        elif n.startswith("Spoiler"):
            L.append((s, T(fl, "stoer", seite=r, nr=int(n[-1]), mal="flaeche")))
        elif n.startswith("Elevator"):
            L.append((s, T("Leitwerk", "hoehenruder", seite=r, nr=1, mal="flaeche")))
        elif n == "Rudder":
            L.append((s, T("Leitwerk", "seitenruder", nr=1, mal="flosse")))
        elif n == "Hstabs":
            L.append((s, T("Leitwerk", mal="flaeche")))
        elif n.startswith(("Wings", "Slat", "Fairing")):
            L += list(schnitt_fluegel(s, 1.9, T, "flaeche"))
        elif n == "Sharklet":
            for r, q in seiten(s, 0.0):
                L.append((q, T("FluegelL" if r < 0 else "FluegelR", mal="spitze")))
        elif n == "Windsheild":
            s.farbe = GLAS
            L.append((s, T("Rumpf", extra="scheibe")))
        elif n == "Fuselage":
            c = s.P.mean(1)
            fin = (c[:, 1] > 2.15) & (c[:, 2] > 10)
            L.append((s.nur(fin), T("Leitwerk", mal="flosse")))
            L.append((s.nur(~fin), T("Rumpf", mal="rumpf")))
        else:
            L.append((s, T("Rumpf", mal="rumpf" if s.bild == "a320" else "roh")))
    for s in B.lies_ac(O + "/Fuselage/res/CFMLEAP1A.ac", O + "/Fuselage/res"):
        n = s.name
        if "Placards" in n or ".003" in n or "Door" in n and "Inner" in n:
            continue
        schiebe(s, 0, 0, 2.25)
        s.bild = "leap"
        for r, q in seiten(s, 0.0):
            i = 1 if r < 0 else 2
            if n.startswith("Fan"):
                L.append((q, T("Motor%d" % i, "fan", nr=i, seite=r)))
            else:
                L.append((q, T("Motor%d" % i, mal="cowl" if n in ("EngineLEAPL", "EngineLEAPR") or n.startswith("Reverser") else "roh")))
    cfg["cowl_z"] = -2.2
    return (*fertig(B, cfg, L), 3)


# ------------------------------------------------------------------ Boeing 737-800
def b738(B, Q):
    T, D = B.Teil, Q + "/Flightradar24/fr24-3d-models/models/b738.glb"
    cfg = dict(laenge=39.5, radius=1.88, bug=-18.5, zier=(.03, .12, .42), zier2=(.86, .12, .14), fahrwerk=False, heck=0.80, mitte_y=0.0, cowl_z=-3.0,
               schrift=("HIMMELSWEIT", -13.0, 1.08, 0.60), motoren=[(-5.15, -1.8, 0), (5.15, -1.8, 0)])
    st = B.lies_gl(D)
    for k in list(B.BILDER):
        if k.startswith(D):
            B.BILDER[k] = B.grau(B.BILDER[k])
    L = []
    for i, s in enumerate(st):
        n = s.name.split("/")[-1]
        if i in (0, 9, 12, 21, 22, 24, 26, 28, 29, 30, 55, 102, 72, 93, 125, 141, 142):
            continue
        schiebe(s, -0.04, -0.6, 1.4)
        r = -1 if s.P[..., 0].mean() < 0 else 1
        fl, mo = ("FluegelL", 1) if r < 0 else ("FluegelR", 2)
        c = s.P.reshape(-1, 3).mean(0)
        if s.bild is None:
            g = s.farbe[0]
            s.farbe = (.60, .615, .635) if g < .38 else ((.68, .695, .715) if g < .5 else (.77, .78, .795))
        ln = n.lower()
        if i in (10, 11):
            s.farbe = GLAS
            L.append((s, T("Rumpf", "fenster", extra="fenster")))
            continue
        if i == 2:
            L.append((B.loecher(s, -17.6, -14.6, -0.2, 1.3), T("Rumpf", extra="scheibe")))
        if "aileron" in ln:
            L.append((s, T(fl, "querruder", seite=r, nr=1)))
        elif "flapi_b" in ln or "flapo_b" in ln:
            L.append((s, T(fl, "klappe", seite=r, nr=1 if "i_b" in ln else 2)))
        elif ln.startswith("spoiler"):
            L.append((s, T(fl, "stoer", seite=r, nr=i)))
        elif "elevator" in ln:
            L.append((s, T("Leitwerk", "hoehenruder", seite=r, nr=1)))
        elif ln == "rudder":
            L.append((s, T("Leitwerk", "seitenruder", nr=1, mal="flosse")))
        elif ln == "vstab":
            L.append((s, T("Leitwerk", mal="flosse")))
        elif "stab" in ln:
            L.append((s, T("Leitwerk")))
        elif ln.startswith("fan"):
            L.append((s, T("Motor%d" % mo, "fan", nr=mo, seite=r)))
        elif any(k in ln for k in ("reverser", "duct", "eng", "tailpipe", "pylon", "scoop")) or i == 62:
            if "engnose" in ln and s.bild is None:
                s.farbe = (.80, .81, .82)
            if any(k in ln for k in ("duct", "engcore")):
                s.farbe = (.25, .25, .26)
                s = B.beidseitig(s)
            L.append((s, T("Motor%d" % mo, mal="cowl" if s.bild else "roh")))
        elif ln == "wingletl":
            s.farbe = cfg["zier"]
            for r2, q in seiten(s, 0.0):
                L.append((q, T("FluegelL" if r2 < 0 else "FluegelR")))
        elif s.bild or i in (17, 31):
            if "door" in ln:
                L.append((B.loecher(s, -99, 99, -3, 3, 0.45), T("Rumpf", "fenster", extra="fenster")))
            L.append((s, T("Rumpf", mal="rumpf" if s.bild else "roh")))
        elif abs(c[0]) > 1.7:
            L.append((s, T(fl)))
        else:
            L.append((s, T("Rumpf")))
    # Schaufelraeder in voller Form vom freien LEAP-Modell, auf den Durchmesser des CFM56 verkleinert
    O = Q + "/legoboyvdlp/a320-family/Models"
    B.BILDER["leap"] = B.grau(B.bild(O + "/Liveries/CFM-NEO/2k/CFM-LEAP-white.png"))
    for s in B.lies_ac(O + "/Fuselage/res/CFMLEAP1A.ac", O + "/Fuselage/res"):
        if s.name.startswith("Fan"):
            r = -1 if s.P[..., 0].mean() < 0 else 1
            s.P = (s.P - np.array([5.63 * r, -2.33, -6.4])) * 0.87 + np.array([5.15 * r, -1.8, -3.95])
            s.bild = "leap"
            L.append((s, T("Motor%d" % (1 if r < 0 else 2), "fan", nr=1 if r < 0 else 2, seite=r)))
    return (*fertig(B, cfg, L), 3)


# ------------------------------------------------------------------ Airbus A350-900
def a359(B, Q):
    T, D = B.Teil, Q + "/Flightradar24/fr24-3d-models/models/a359.glb"
    cfg = dict(laenge=66.8, radius=2.98, bug=-31.4, zier=(.02, .09, .27), zier2=(.12, .62, .80), fahrwerk=False, heck=0.80, mitte_y=0.0, cowl_z=-6.4, flaechenfarbe=np.array([.84, .86, .885]), fein=0.012, leer=(-19, -9.5, -3.2, -0.15),
               schrift=("HIMMELSWEIT", -24.0, 1.72, 0.95), motoren=[(-10.35, -2.97, 0), (10.35, -2.97, 0)])
    st = B.lies_gl(D)
    haupt = D + ":a350xwb_png_001"
    b = np.asarray(B.BILDER[haupt])
    B.BILDER["a350roh"] = B.BILDER[haupt]
    B.BILDER[haupt] = B.entlogo(B.BILDER[haupt])
    B.BILDER[D + ":wings_png_001"] = B.grau(B.BILDER[D + ":wings_png_001"])
    L = []
    for i, s in enumerate(st):
        n = s.name.split("/")[-1]
        schiebe(s, 0.25, -3.97, -2.9)
        r = -1 if s.P[..., 0].mean() < 0 else 1
        fl, mo = ("FluegelL", 1) if r < 0 else ("FluegelR", 2)
        if n in ("Cube", "Cube_001", "Cube_002", "Cube_003", "Cube_007", "Cube_009", "Cube_013", "left_wing_lamp", "right_wing_lamp") or n.startswith("Cylinder"):
            continue
        if n.startswith("aileron"):
            L.append((s, T(fl, "querruder", seite=r, nr=1, mal="flaeche")))
        elif n in ("flap1", "flap2", "flap3", "flap4"):
            L.append((s, T(fl, "klappe", seite=r, nr=1 if n in ("flap2", "flap3") else 2, mal="flaeche")))
        elif n.startswith("sb"):
            L.append((s, T(fl, "stoer", seite=r, nr=int(n[2:]), mal="flaeche")))
        elif n.startswith("elevator"):
            L.append((s, T("Leitwerk", "hoehenruder", seite=r, nr=1, mal="flaeche")))
        elif n == "rudder":
            L.append((B.seitenbild(s), T("Leitwerk", "seitenruder", nr=1, mal="flosse")))
        elif n == "Fuselage_002":
            L.append((B.seitenbild(s), T("Leitwerk", mal="flosse")))
        elif n.startswith("hstab"):
            L.append((s, T("Leitwerk", mal="flaeche")))
        elif n == "cabin_windows":
            L.append((s, T("Rumpf", "fenster", extra="fenster")))
        elif n in ("Windshield", "Fuselage_000"):
            s.farbe = GLAS
            s.bild = None
            L.append((s, T("Rumpf", extra="scheibe")))
        elif n.startswith(("fan", "cone")):
            if s.bild == haupt:
                s.bild = "a350roh"
            L.append((s, T("Motor%d" % mo, "fan", nr=mo, seite=r)))
        elif n in ("Nacelle", "eng_reverser", "engine_chrome", "Cube_030", "Cube_004") or n.startswith("Engine_"):
            for r2, q in seiten(s, 0.0):
                if n in ("Cube_030", "Cube_004"):
                    q.bild = "a350roh"
                if n == "engine_chrome":
                    q.farbe = (.45, .44, .42)
                L.append((q, T("Motor%d" % (1 if r2 < 0 else 2), mal="cowl" if n in ("Nacelle", "eng_reverser") else "roh")))
        elif n.startswith("winglet"):
            L.append((s, T(fl, mal="spitze")))
        elif n.startswith(("wing_", "slat", "flap", "right_main_door_0")):
            L.append((s, T(fl, mal="flaeche")))
        elif n in ("left_main_door_2", "right_main_door_2"):
            L.append((s, T(fl, mal="flaeche")))
        else:
            if "door" in n:
                L.append((B.loecher(s, -99, 99, -3, 4, 0.6), T("Rumpf", "fenster", extra="fenster")))
            L.append((s, T("Rumpf", mal="rumpf" if s.bild else "roh")))
    return (*fertig(B, cfg, L), 3)


# ------------------------------------------------------------------ Boeing 747-8 als Frachter
def b748(B, Q):
    T, D = B.Teil, Q + "/Flightradar24/fr24-3d-models/models/b748.glb"
    cfg = dict(laenge=76.3, radius=3.25, bug=-34.6, zier=(.70, .13, .04), zier2=(.98, .62, .10), fahrwerk=False, heck=0.80, mitte_y=0.0, cowl_z=99, flaechenfarbe=np.array([.80, .815, .835]), fein=0.012,
               schrift=("HIMMELSWEIT CARGO", -16.0, 1.35, 1.55), motoren=[(-21.05, -1.65, 0), (-11.95, -2.85, 0), (11.95, -2.85, 0), (21.05, -1.65, 0)])
    st = B.lies_gl(D)
    for k in list(B.BILDER):
        if k.startswith(D) and "turbofan" not in k:
            B.BILDER[k] = B.grau(B.BILDER[k])
    L = []
    klappen = {32: (1, 2), 33: (-1, 2), 34: (1, 1), 35: (-1, 1), 36: (1, 1), 37: (-1, 1)}
    for i, s in enumerate(st):
        if i in (43, 44, 47, 133, 141, 142, 144, 145, 146, 147, 157) or i >= 190 or 153 <= i <= 156 or (s.bild and ("cockpit" in s.bild or "carpet" in s.bild)):
            continue
        schiebe(s, 0.08, -4.75, -0.7)
        r = -1 if s.P[..., 0].mean() < 0 else 1
        fl = "FluegelL" if r < 0 else "FluegelR"
        x = abs(s.P[..., 0]).max()
        if i in klappen:
            L.append((s, T(fl, "klappe", seite=r, nr=klappen[i][1], mal="flaeche")))
        elif i in (38, 39, 40, 41):
            L.append((s, T(fl, "querruder", seite=r, nr=1 if i < 40 else 2, mal="flaeche")))
        elif 49 <= i <= 101:
            for r2, q in seiten(s, 0.0):
                a = abs(q.P[..., 0]).mean() > 16
                mo = (1 if a else 2) if r2 < 0 else (4 if a else 3)
                if i in (80, 81, 82, 83, 94, 95, 96, 97):
                    L.append((q, T("Motor%d" % mo, "fan", nr=mo, seite=r2)))
                elif 72 <= i <= 79 or 49 <= i <= 56:
                    L.append((q, T("Motor%d" % mo, mal="cowl")))
                else:
                    if 86 <= i <= 89:
                        q.farbe = (.74, .75, .76)
                    L.append((q, T("Motor%d" % mo)))
        elif "elevator" in s.name:
            L.append((s, T("Leitwerk", "hoehenruder", seite=r, nr=1, mal="flaeche")))
        elif "hstab" in s.name:
            L.append((s, T("Leitwerk", mal="flaeche")))
        elif i in (172, 173):
            L.append((B.seitenbild(s), T("Leitwerk", mal="flosse")))
        elif s.bild and "wings" in s.bild:
            for q, t in schnitt_fluegel(s, 3.1, T, "flaeche"):
                L.append((q, t))
        elif i in range(149, 157) or i in (126, 130, 158):
            L.append((B.loecher(s, -33, -26, 1.8, 4.8, 3), T("Rumpf", extra="scheibe")))
            u = B.loecher(s, -30, 30, -6, -0.5, 12)
            u.farbe = (.45, .47, .50)
            L.append((u, T("Rumpf")))
            L.append((s, T("Rumpf", mal="rumpf")))
        else:
            if s.bild and "fuselage" in s.bild:
                L.append((B.seitenbild(s), T("Leitwerk", mal="flosse")))
            else:
                L.append((s, T("Rumpf", mal="roh")))
    return (*fertig(B, cfg, L), 3)


HOLE = dict(C172=c172, ATR72=atr, A20N=a320, B738=b738, A359=a359, B748F=b748)

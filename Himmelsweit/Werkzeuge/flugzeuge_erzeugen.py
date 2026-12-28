#!/usr/bin/env python3
"""Erzeugt die JSBSim-Dateien der drei Himmelsweit-Flugzeuge aus den Kennwerten unten.

Aufruf:  python Werkzeuge/flugzeuge_erzeugen.py
Danach   Tests/  bauen und laufen lassen - dort werden Start, Steigen, Abriss, Gleiten und Landung geprueft.

Koordinaten: Meter, Ursprung im Leer-Schwerpunkt, x nach hinten, y nach rechts, z nach oben (JSBSim-Strukturachsen).
Alle Beiwerte sind eigene, aus Lehrbuch-Naeherungen abgeleitete Werte und keinem realen Muster zugeordnet.
"""
import math
from pathlib import Path

ZIEL = Path(__file__).resolve().parent.parent / "Content" / "Flugdaten"

FLUGZEUGE = {
    "wolkenreiter": dict(
        S=16.2, b=11.0, c=1.49, leer=740, ixx=1300, iyy=1850, izz=2700,
        pilot=(85, -0.3, -0.35, 0.0), last=(0.25, 0, 0.0),
        CL0=0.30, CLa=4.9, abriss=15.5, CLq=3.9, CLde=0.43,
        CD0=0.029, e=0.78, CDbeta=0.17, CDgear=0.0,
        dCLf=0.62, dCDf=0.055, dCmf=-0.06, dCLs=0.0, dCDs=0.0,
        CYb=-0.31, CYdr=0.19, Clb=-0.089, Clp=-0.47, Clr=0.096, Clda=0.17, Cldr=0.015,
        Cm0=0.035, Cma=-0.95, Cmq=-12.5, Cmadot=-5.0, Cmde=-1.15,
        Cnb=0.068, Cnp=-0.03, Cnr=-0.10, Cnda=-0.02, Cndr=-0.068,
        ruder=(24, 18, 18), klappen_s=5, fahrwerk_s=0,
        raeder=[("BUG", -1.35, 0, -1.22, 26000, 3500, 18, "NONE"),
                ("LINKS", 0.32, -1.25, -1.22, 48000, 5000, 0, "LEFT"),
                ("RECHTS", 0.32, 1.25, -1.22, 48000, 5000, 0, "RIGHT")],
        rumpf=[("NASE", -2.1, 0, -0.35), ("HECK", 5.0, 0, -0.02), ("LTIP", 0.0, -5.5, 0.9), ("RTIP", 0.0, 5.5, 0.9)],
        tank=(155, 0.25), triebwerk="hw_kolben180", schub="hw_propeller193", schub_ort=(-2.1, 0, 0.0),
    ),
    "stillwind": dict(
        S=10.5, b=15.0, c=0.72, leer=250, ixx=900, iyy=480, izz=1330,
        pilot=(85, -0.55, 0, 0.0), last=(-0.1, 0, 0.0),
        CL0=0.42, CLa=5.6, abriss=13.0, CLq=5.0, CLde=0.45,
        CD0=0.0095, e=0.92, CDbeta=0.10, CDgear=0.0,
        dCLf=0.0, dCDf=0.0, dCmf=0.0, dCLs=-0.22, dCDs=0.052,
        CYb=-0.33, CYdr=0.14, Clb=-0.10, Clp=-0.54, Clr=0.14, Clda=0.20, Cldr=0.006,
        Cm0=0.06, Cma=-0.85, Cmq=-16.0, Cmadot=-4.5, Cmde=-1.25,
        Cnb=0.055, Cnp=-0.05, Cnr=-0.06, Cnda=-0.016, Cndr=-0.045,
        ruder=(22, 20, 25), klappen_s=1, fahrwerk_s=0,
        raeder=[("SPORN", 3.9, 0, -0.10, 9000, 900, 20, "NONE"),
                ("RADL", -0.25, -0.18, -0.72, 26000, 2200, 0, "LEFT"),
                ("RADR", -0.25, 0.18, -0.72, 26000, 2200, 0, "RIGHT")],
        rumpf=[("NASE", -2.1, 0, -0.42), ("LTIP", 0.0, -7.5, 0.35), ("RTIP", 0.0, 7.5, 0.35)],
        crash=[], tank=None, triebwerk=None, bodenlage=8.4,
    ),
    "blitzfalk": dict(
        S=16.8, b=9.8, c=1.85, leer=2850, ixx=4600, iyy=13800, izz=17600,
        pilot=(170, -1.8, 0, 0.2), last=(0.2, 0, 0.0),
        CL0=0.12, CLa=4.7, abriss=16.0, CLq=4.5, CLde=0.50,
        CD0=0.021, e=0.80, CDbeta=0.20, CDgear=0.020,
        dCLf=0.65, dCDf=0.050, dCmf=-0.04, dCLs=-0.05, dCDs=0.050,
        CYb=-0.70, CYdr=0.18, Clb=-0.080, Clp=-0.42, Clr=0.10, Clda=0.12, Cldr=0.010,
        Cm0=0.02, Cma=-0.75, Cmq=-13.0, Cmadot=-5.0, Cmde=-1.30,
        Cnb=0.12, Cnp=-0.03, Cnr=-0.20, Cnda=-0.004, Cndr=-0.080,
        ruder=(22, 18, 22), klappen_s=7, fahrwerk_s=6,
        raeder=[("BUG", -3.3, 0, -1.40, 110000, 12000, 30, "NONE"),
                ("LINKS", 0.55, -1.35, -1.40, 210000, 24000, 0, "LEFT"),
                ("RECHTS", 0.55, 1.35, -1.40, 210000, 24000, 0, "RIGHT")],
        rumpf=[("NASE", -5.0, 0, -0.45), ("HECK", 4.8, 0, -0.35), ("LTIP", 0.4, -4.9, -0.2), ("RTIP", 0.4, 4.9, -0.2)],
        tank=(900, 0.1), triebwerk="hw_strahl15", schub="direkt", schub_ort=(4.5, 0, 0.0),
    ),
}


def cl_alpha(f, grad):
    """Auftriebsbeiwert ueber den ganzen Anstellwinkelbereich: linear, runder Scheitel, Abriss, ebene Platte."""
    a = math.radians(grad)
    linear = f["CL0"] + f["CLa"] * a
    platte = 1.05 * math.sin(2 * a)
    def anteil(x, mitte, breite):
        return 1 / (1 + math.exp(-(x - mitte) / breite))
    neg = -(f["abriss"] - 3 + math.degrees(f["CL0"] / f["CLa"]) * 1.0)
    w = max(anteil(grad, f["abriss"] + 2.0, 1.1), anteil(-grad, -neg + 2.0, 1.1))
    return linear * (1 - w) + platte * w


def cd_abriss(f, grad):
    a = abs(grad)
    s = min(max((a - f["abriss"]) / 12, 0), 1)
    return 1.6 * math.sin(math.radians(a)) ** 2 * s


def tabelle(zeilen):
    return "\n".join(f"              {x:9.4f} {y:9.5f}" for x, y in zeilen)


def fkt(name, *teile):
    innen = "\n".join("          " + (t if t.startswith("<") else (f"<property>{t}</property>" if "/" in t else f"<value>{t}</value>")) for t in teile)
    return f"""      <function name="aero/coefficient/{name}">
        <product>
{innen}
        </product>
      </function>"""


def tab(prop, zeilen):
    return f"""<table>
            <independentVar lookup="row">{prop}</independentVar>
            <tableData>
{tabelle(zeilen)}
            </tableData>
          </table>"""


def kontakt(art, name, x, y, z, k, d, lenk=0, bremse="NONE", einziehbar=0):
    rad = art == "BOGEY"
    return f"""    <contact type="{art}" name="{name}">
      <location unit="M"><x>{x}</x><y>{y}</y><z>{z}</z></location>
      <static_friction>{0.8 if rad else 0.45}</static_friction>
      <dynamic_friction>{0.55 if rad else 0.4}</dynamic_friction>
      <rolling_friction>{0.02 if rad else 0.4}</rolling_friction>
      <spring_coeff unit="N/M">{k}</spring_coeff>
      <damping_coeff unit="N/M/SEC">{d}</damping_coeff>
      <max_steer unit="DEG">{lenk}</max_steer>
      <brake_group>{bremse}</brake_group>
      <retractable>{einziehbar}</retractable>
    </contact>"""


def ruder(kanal, eingang, trim, grad, ausgang, vz=1):
    return f"""    <channel name="{kanal}">
      <summer name="hw/{kanal}-summe">
        <input>{eingang}</input>
        {f'<input>{trim}</input>' if trim else ''}
        <clipto><min>-1</min><max>1</max></clipto>
      </summer>
      <aerosurface_scale name="hw/{kanal}-ziel">
        <input>hw/{kanal}-summe</input>
        <range><min>{-grad * 0.0174533:.5f}</min><max>{grad * 0.0174533:.5f}</max></range>
      </aerosurface_scale>
      <actuator name="hw/{kanal}-stellglied">
        <input>hw/{kanal}-ziel</input>
        <lag>18</lag>
        <output>{ausgang}</output>
      </actuator>
    </channel>"""


def fahrt(name, befehl, ausgang, sekunden):
    if sekunden <= 0:
        return ""
    return f"""    <channel name="{name}">
      <kinematic name="hw/{name}">
        <input>{befehl}</input>
        <traverse>
          <setting><position>0</position><time>0</time></setting>
          <setting><position>1</position><time>{sekunden}</time></setting>
        </traverse>
        <output>{ausgang}</output>
      </kinematic>
    </channel>"""


def flugzeug(name, f):
    ar = f["b"] ** 2 / f["S"]
    k = 1 / (math.pi * f["e"] * ar)
    winkel = [-90, -60, -40, -30, -24, -20, -17, -15, -12, -8, -4, 0, 4, 8, 10, 12, 13, 14, 15, 16, 17, 18, 20, 23, 27, 32, 40, 60, 90]
    einz = 1 if f["fahrwerk_s"] else 0
    cg_h = -min(r[3] for r in f["raeder"][1:])
    raeder = "\n".join(kontakt("BOGEY", n, x, y, z, kk, d, l, br, einz) for n, x, y, z, kk, d, l, br in f["raeder"])
    kr = sum(r[4] for r in f["raeder"])
    rumpf = "\n".join(kontakt("STRUCTURE", n, x, y, z, round(kr * 0.8), round(kr * 0.06)) for n, x, y, z in f["rumpf"])
    # Heckberuehrung beim Abheben ist unschoen, aber kein Absturz
    crash = f.get("crash", [i for i, r in enumerate(f["rumpf"]) if r[0] != "HECK"])
    crash_xml = "".join(f"<property>contact/unit[{3 + i}]/WOW</property>" for i in crash) + "<value>0</value><value>0</value>"
    ab = f["abriss"]
    clp = [(0, f["Clp"]), (ab - 1, f["Clp"]), (ab + 2, f["Clp"] * 0.15), (ab + 5, -f["Clp"] * 0.18), (ab + 12, f["Clp"] * 0.3), (60, f["Clp"] * 0.3)]
    ruderwirk = [(0, 1), (ab, 1), (ab + 6, 0.6), (45, 0.35)]
    q, S, b, c = "aero/qbar-psf", "metrics/Sw-sqft", "metrics/bw-ft", "metrics/cbarw-ft"
    b2v, c2v = "aero/bi2vel", "aero/ci2vel"
    bodenauftrieb = [(0, 1.14), (0.1, 1.10), (0.3, 1.045), (0.6, 1.01), (1.0, 1.0)]
    bodenwid = [(0, 0.40), (0.1, 0.52), (0.3, 0.76), (0.6, 0.93), (1.0, 1.0)]
    hb = "aero/h_b-mac-ft"
    antrieb = ""
    if f["triebwerk"]:
        x, y, z = f["schub_ort"]
        antrieb = f"""  <propulsion>
    <engine file="{f['triebwerk']}">
      <feed>0</feed>
      <thruster file="{f['schub']}">
        <location unit="M"><x>{x}</x><y>{y}</y><z>{z}</z></location>
        <orient unit="DEG"><roll>0</roll><pitch>0</pitch><yaw>0</yaw></orient>
        {'<sense>1</sense><p_factor>4</p_factor>' if 'propeller' in f['schub'] else ''}
      </thruster>
    </engine>
    <tank type="FUEL">
      <location unit="M"><x>{f['tank'][1]}</x><y>0</y><z>0</z></location>
      <capacity unit="KG">{f['tank'][0]}</capacity>
      <contents unit="KG">{f['tank'][0] * 0.7:.1f}</contents>
    </tank>
  </propulsion>"""
    tank_lb = f["tank"][0] / 0.45359237 if f["tank"] else 0
    boden = f.get("bodenlage", 0.0)
    pm = f["pilot"]
    return f"""<?xml version="1.0"?>
<!-- Erzeugt von Werkzeuge/flugzeuge_erzeugen.py - Werte dort aendern, nicht hier. -->
<fdm_config name="{name}" version="2.0" release="BETA">
  <fileheader>
    <author>Himmelsweit</author>
    <description>Fiktives Flugzeug {name}</description>
  </fileheader>
  <metrics>
    <wingarea unit="M2">{f['S']}</wingarea>
    <wingspan unit="M">{f['b']}</wingspan>
    <chord unit="M">{f['c']}</chord>
    <htailarea unit="M2">2.0</htailarea><htailarm unit="M">4.5</htailarm>
    <vtailarea unit="M2">1.5</vtailarea><vtailarm unit="M">4.5</vtailarm>
    <location name="AERORP" unit="M"><x>0</x><y>0</y><z>0</z></location>
    <location name="EYEPOINT" unit="M"><x>-0.3</x><y>-0.28</y><z>0.55</z></location>
    <location name="VRP" unit="M"><x>0</x><y>0</y><z>0</z></location>
  </metrics>
  <mass_balance>
    <ixx unit="KG*M2">{f['ixx']}</ixx><iyy unit="KG*M2">{f['iyy']}</iyy><izz unit="KG*M2">{f['izz']}</izz>
    <emptywt unit="KG">{f['leer']}</emptywt>
    <location name="CG" unit="M"><x>0</x><y>0</y><z>0</z></location>
    <pointmass name="Pilot"><weight unit="KG">{pm[0]}</weight>
      <location unit="M"><x>{pm[1]}</x><y>{pm[2]}</y><z>{pm[3]}</z></location></pointmass>
    <pointmass name="Zuladung"><weight unit="KG">0</weight>
      <location unit="M"><x>{f['last'][0]}</x><y>{f['last'][1]}</y><z>{f['last'][2]}</z></location></pointmass>
  </mass_balance>
  <ground_reactions>
{raeder}
{rumpf}
  </ground_reactions>
{antrieb}
  <flight_control name="Himmelsweit">
    <property value="{tank_lb:.2f}">hw/tank-capacity-lbs</property>
    <property value="{cg_h - 0.05:.3f}">hw/cg-height-m</property>
    <property value="{boden}">hw/ground-pitch-deg</property>
    <property value="{ab}">hw/stall-alpha-deg</property>
{ruder("hoehenruder", "fcs/elevator-cmd-norm", "fcs/pitch-trim-cmd-norm", f['ruder'][0], "fcs/elevator-pos-rad")}
{ruder("querruder", "fcs/aileron-cmd-norm", "fcs/roll-trim-cmd-norm", f['ruder'][1], "fcs/left-aileron-pos-rad")}
{ruder("seitenruder", "fcs/rudder-cmd-norm", "fcs/yaw-trim-cmd-norm", f['ruder'][2], "fcs/rudder-pos-rad")}
{fahrt("klappen", "fcs/flap-cmd-norm", "fcs/flap-pos-norm", f['klappen_s'])}
{fahrt("fahrwerk", "gear/gear-cmd-norm", "gear/gear-pos-norm", f['fahrwerk_s'])}
{fahrt("bremsklappen", "fcs/speedbrake-cmd-norm", "fcs/speedbrake-pos-norm", 1.0)}
    <channel name="Struktur">
      <fcs_function name="hw/structure-contact">
        <function><sum>{crash_xml}</sum></function>
      </fcs_function>
    </channel>
  </flight_control>
  <aerodynamics>
    <function name="aero/hw/ruderwirkung">
      {tab("aero/alpha-deg", ruderwirk)}
    </function>
    <axis name="LIFT">
{fkt("CLalpha", q, S, tab(hb, bodenauftrieb), tab("aero/alpha-deg", [(w, cl_alpha(f, w)) for w in winkel]))}
{fkt("CLklappen", q, S, "fcs/flap-pos-norm", "aero/hw/ruderwirkung", str(f['dCLf']))}
{fkt("CLspoiler", q, S, "fcs/speedbrake-pos-norm", str(f['dCLs']))}
{fkt("CLq", q, S, "velocities/q-aero-rad_sec", c2v, str(f['CLq']))}
{fkt("CLde", q, S, "fcs/elevator-pos-rad", str(f['CLde']))}
    </axis>
    <axis name="DRAG">
{fkt("CD0", q, S, str(f['CD0']))}
{fkt("CDi", q, S, "aero/cl-squared", tab(hb, bodenwid), f"{k:.5f}")}
{fkt("CDabriss", q, S, tab("aero/alpha-deg", [(w, cd_abriss(f, w)) for w in winkel]))}
{fkt("CDmach", q, S, tab("velocities/mach", [(0, 0), (0.74, 0), (0.80, 0.012), (0.90, 0.07), (1.0, 0.12)]))}
{fkt("CDbeta", q, S, tab("aero/beta-deg", [(-90, 1.0), (-20, f['CDbeta'] * 0.35), (0, 0), (20, f['CDbeta'] * 0.35), (90, 1.0)]))}
{fkt("CDklappen", q, S, "fcs/flap-pos-norm", str(f['dCDf']))}
{fkt("CDspoiler", q, S, "fcs/speedbrake-pos-norm", str(f['dCDs']))}
{fkt("CDfahrwerk", q, S, "gear/gear-pos-norm", str(f['CDgear']))}
    </axis>
    <axis name="SIDE">
{fkt("CYb", q, S, "aero/beta-rad", str(f['CYb']))}
{fkt("CYdr", q, S, "fcs/rudder-pos-rad", str(f['CYdr']))}
    </axis>
    <axis name="ROLL">
{fkt("Clb", q, S, b, "aero/beta-rad", str(f['Clb']))}
{fkt("Clp", q, S, b, b2v, "velocities/p-aero-rad_sec", tab("aero/alpha-deg", clp))}
{fkt("Clr", q, S, b, b2v, "velocities/r-aero-rad_sec", str(f['Clr']))}
{fkt("Clda", q, S, b, "fcs/left-aileron-pos-rad", "aero/hw/ruderwirkung", str(f['Clda']))}
{fkt("Cldr", q, S, b, "fcs/rudder-pos-rad", str(f['Cldr']))}
    </axis>
    <axis name="PITCH">
{fkt("Cm0", q, S, c, str(f['Cm0']))}
{fkt("Cmalpha", q, S, c, tab("aero/alpha-deg", [(-90, 0.8), (-30, -f['Cma'] * 0.5236), (0, 0), (ab, f['Cma'] * math.radians(ab)), (ab + 5, f['Cma'] * math.radians(ab + 5) - 0.10), (45, f['Cma'] * 0.6 - 0.1), (90, -0.9)]))}
{fkt("Cmq", q, S, c, c2v, "velocities/q-aero-rad_sec", str(f['Cmq']))}
{fkt("Cmadot", q, S, c, c2v, "aero/alphadot-rad_sec", str(f['Cmadot']))}
{fkt("Cmde", q, S, c, "fcs/elevator-pos-rad", "aero/hw/ruderwirkung", str(f['Cmde']))}
{fkt("Cmklappen", q, S, c, "fcs/flap-pos-norm", str(f['dCmf']))}
    </axis>
    <axis name="YAW">
{fkt("Cnb", q, S, b, "aero/beta-rad", str(f['Cnb']))}
{fkt("Cnp", q, S, b, b2v, "velocities/p-aero-rad_sec", str(f['Cnp']))}
{fkt("Cnr", q, S, b, b2v, "velocities/r-aero-rad_sec", str(f['Cnr']))}
{fkt("Cnda", q, S, b, "fcs/left-aileron-pos-rad", str(f['Cnda']))}
{fkt("Cndr", q, S, b, "fcs/rudder-pos-rad", "aero/hw/ruderwirkung", str(f['Cndr']))}
    </axis>
  </aerodynamics>
</fdm_config>
"""


KOLBEN = """<?xml version="1.0"?>
<piston_engine name="hw_kolben180">
  <minmp unit="INHG">9.0</minmp>
  <maxmp unit="INHG">28.6</maxmp>
  <displacement unit="IN3">360</displacement>
  <maxhp>180</maxhp>
  <bsfc>0.38</bsfc>
  <cycles>4</cycles>
  <idlerpm>600</idlerpm>
  <maxrpm>2700</maxrpm>
  <maxthrottle>1.0</maxthrottle>
  <minthrottle>0.1</minthrottle>
</piston_engine>
"""

PROPELLER = """<?xml version="1.0"?>
<propeller name="hw_propeller193">
  <ixx unit="KG*M2">2.2</ixx>
  <diameter unit="IN">76</diameter>
  <numblades>2</numblades>
  <minpitch>21</minpitch><maxpitch>21</maxpitch>
  <table name="C_THRUST" type="internal"><tableData>
    0.0 0.0920
    0.2 0.0880
    0.4 0.0760
    0.6 0.0600
    0.7 0.0510
    0.8 0.0390
    0.9 0.0230
    1.0 0.0050
    1.1 -0.0140
    1.3 -0.0420
    2.0 -0.0800
    5.0 -0.0900
  </tableData></table>
  <table name="C_POWER" type="internal"><tableData>
    0.0 0.0590
    0.2 0.0600
    0.4 0.0580
    0.6 0.0510
    0.7 0.0455
    0.8 0.0375
    0.9 0.0270
    1.0 0.0145
    1.1 0.0010
    1.3 -0.0160
    2.0 -0.0350
    5.0 -0.0400
  </tableData></table>
</propeller>
"""


def strahl():
    hoehen = [-10000, 0, 10000, 20000, 30000, 40000, 50000, 60000]
    kopf = " " * 10 + " ".join(f"{h:7d}" for h in hoehen)
    def dichte(h):
        return math.exp(-max(h, 0) / 29000) if h >= 0 else 1.15
    mil, leer = [], []
    for m in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0):
        mil.append(f"{m:8.1f}  " + " ".join(f"{(0 if h == 60000 else dichte(h) * (1 - 0.42 * m + 0.38 * m * m)):7.4f}" for h in hoehen))
        leer.append(f"{m:8.1f}  " + " ".join(f"{(0 if h == 60000 else (0.055 - 0.11 * m) * dichte(h)):7.4f}" for h in hoehen))
    def block(n, z):
        return f"""  <function name="{n}"><table>
    <independentVar lookup="row">velocities/mach</independentVar>
    <independentVar lookup="column">atmosphere/density-altitude</independentVar>
    <tableData>
{kopf}
{chr(10).join(z)}
    </tableData></table></function>"""
    return f"""<?xml version="1.0"?>
<turbine_engine name="hw_strahl15">
  <milthrust unit="LBS">3400</milthrust>
  <bypassratio>1.2</bypassratio>
  <tsfc>0.62</tsfc>
  <bleed>0.02</bleed>
  <idlen1>28</idlen1><idlen2>55</idlen2>
  <maxn1>100</maxn1><maxn2>100</maxn2>
  <augmented>0</augmented><injected>0</injected>
{block("IdleThrust", leer)}
{block("MilThrust", mil)}
</turbine_engine>
"""


if __name__ == "__main__":
    for name, f in FLUGZEUGE.items():
        ordner = ZIEL / "aircraft" / name
        ordner.mkdir(parents=True, exist_ok=True)
        (ordner / f"{name}.xml").write_text(flugzeug(name, f), encoding="utf-8")
    e = ZIEL / "engine"
    e.mkdir(parents=True, exist_ok=True)
    (e / "hw_kolben180.xml").write_text(KOLBEN)
    (e / "hw_propeller193.xml").write_text(PROPELLER)
    (e / "hw_strahl15.xml").write_text(strahl())
    (e / "direkt.xml").write_text('<?xml version="1.0"?>\n<direct name="direkt"/>\n')
    print("Flugzeugdaten geschrieben nach", ZIEL)

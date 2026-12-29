"""Schreibt MATERIALIEN.md und GERAETE.md aus Quelltext, FBX und geraete.csv."""
import re,csv,os,glob
H=os.path.dirname(os.path.abspath(__file__))+'/..'; M={}
for d in('figuren','flugzeug','orte','orte2','export'):
    s=open(f'{H}/quellen/{d}.py',encoding='utf-8').read()
    for m in re.finditer(r"\bmat\('(\w+)',(None|'\w+'),?((?:[^()]|\([^()]*\))*)\)",s):
        a=m[3]; f=re.match(r'\s*\(([^)]*)\)',a); k=dict(re.findall(r'(\w+)=([\d.]+)',a)); M[m[1]]=(None if m[2]=='None' else m[2].strip("'"),[float(q) for q in f[1].split(',')] if f else [1,1,1],k)
for i,f in enumerate(((.16,.07,.035),(.05,.075,.05),(.10,.03,.028),(.035,.05,.085),(.24,.19,.12))): M[f'Koffer{i}']=(None,list(f),{'r':'0.5'})
import json
used=set()
for f in glob.glob(H+'/assets/Meshes/*.fbx'): used|={x.decode() for x in re.findall(rb'MI_(\w+)\x00\x01Material',open(f,'rb').read())}
J=json.load(open(H+'/quellen/ph_farben.json')) if os.path.exists(H+'/quellen/ph_farben.json') else {}
for n in used:
    if n.startswith('PH_'): M[n]=(n,[1,1,1],{}) if os.path.exists(f'{H}/assets/Texturen/T_{n}_BC.jpg') else (None,[round(q,3) for q in J[n][0]],{'r':str(J[n][1]),'m':str(J[n][2])})
assert used and not used-set(M),used-set(M)
o=['# REIHE 13: Materialien','','Farbwerte direkt bei `Constant3Vector` (R, G, B) eintragen.','','## Mit Textur','','| Material | Texturen | Tönung R, G, B | Rauheit |','|---|---|---|---|']
z=lambda v:', '.join(f'{x:g}' for x in v)
o+=[f"| MI_{n} | T_{M[n][0]}_BC, _N, _ORM | {z(M[n][1])} | {M[n][2].get('r','aus ORM (Grün)')} |" for n in sorted(used) if M[n][0]]
o+=['','## Nur Farbe','','| Material | Farbe R, G, B | Rauheit | Metall | Leuchten (Emissive) |','|---|---|---|---|---|']
o+=[f"| MI_{n} | {z(M[n][1])} | {M[n][2].get('r','0.5')} | {M[n][2].get('m','0')} | {'Farbe × '+M[n][2]['e'] if 'e' in M[n][2] else '–'} |" for n in sorted(used) if not M[n][0] and n!='Flamme']
o+=['','## Feuer','','`MI_Flamme` ist kein normales Material. Die Schritte stehen in `ANLEITUNG.md`, Schritt 3.']
open(H+'/MATERIALIEN.md','w',encoding='utf-8').write('\n'.join(o)+'\n')
E_={'Button':'`Interact Time`: 0,5 Sekunden. Text kommt aus dem Code','Player Spawn Pad':'`Use as Island Start`: an, im Spiel unsichtbar','Item Granter':'Gegenstand: **Flashlight** (Kategorie Items). `Equip Granted Item: Yes`, `Receiving Players: Triggering Player`','End Game':'`What to End: End Round`','First Person Camera':'Für alle Spieler automatisch beim Spielstart hinzufügen','Fixed Point Camera':'**Nicht** automatisch hinzufügen. Sichtfeld 90. Kamera schaut in Drehrichtung, leicht nach unten (Pitch etwa −22)','Deko-Mesh':'Nur Dekoration aus `Props.fbx`, direkt in die Szene ziehen','Figur (Prop)':'Umgewandelter Prop, Kollision aus','Prop (Tor)':'Umgewandelter Prop, Kollision an','reihe13_spiel_device (Verse)':'Drehung 0, hier kommen alle Verknüpfungen hinein','Audio Player (für einen Spieler)':'`Can Be Heard By: Instigator Only`, `Play Location: Instigating Player`, `Enable Volume Attenuation: Off`, kein Autostart. `Audio`: S_ + Name hinter „Ton_“','Audio Player (Dauerton am Ort)':'Autostart an, Wiederholung (Loop) an, Reichweite 40 m. `Audio`: S_Wind oder S_Tiefe','Customizable Light (Punkt, warm)':'Farbe R 255 G 200 B 130, Reichweite 5 m, beim Start an','Customizable Light (Punkt, orange)':'Farbe R 255 G 110 B 30, Reichweite 8 m, beim Start an, Flackern (Rhythm) leicht','Customizable Light (Punkt, kaltweiß)':'Farbe R 190 G 235 B 255, Reichweite 10 m, beim Start an','Customizable Light (Spot, türkis)':'Farbe R 160 G 235 B 220, zeigt senkrecht nach unten (Pitch −90), höchste Stärke, Reichweite 20 m'}
G={}
for g in csv.DictReader(open(H+'/geraete.csv',encoding='utf-8')): G.setdefault(g['Typ'],[]).append(g)
assert set(G)==set(E_),set(G)^set(E_)
o=['# REIHE 13: alle Geräte und Dinge','','Positionen in cm für `Location`, Drehung für `Rotation` Z.','']
for t,l in G.items(): o+=[f'## {t} ({len(l)}×)','',f'**Einstellungen:** {E_[t]}','','| Name | X | Y | Z | Drehung |','|---|---|---|---|---|']+[f"| {g['Name']} | {g['X']} | {g['Y']} | {g['Z']} | {g['Drehung']} |" for g in l]+['']
open(H+'/GERAETE.md','w',encoding='utf-8').write('\n'.join(o)); print(len(used),'Materialien,',sum(map(len,G.values())),'Geraete')

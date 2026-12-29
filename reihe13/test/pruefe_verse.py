#!/usr/bin/env python3
"""Statische Pruefung der Verse-Dateien. Ersetzt NICHT den Compiler in UEFN.
Findet: Tabs, falsche Einrueckung, offene Klammern, unbekannte Namen, falsche
Klammerart bei fehlbaren Aufrufen, falsche Argumentzahl, Namens-Schatten."""
import re, sys, glob, os
HIER = os.path.dirname(os.path.abspath(__file__))
fehler = []
# Name -> (Aufrufart, erlaubte Argumentzahlen). '(' = immer, '[' = kann fehlschlagen
API = {
 # Geraete
 'Subscribe':('(',{1}),'Enable':('(',{0}),'Disable':('(',{0}),'SetInteractionText':('(',{1}),
 'SetInteractionTime':('(',{1}),'GrantItem':('(',{1}),'Play':('(',{0,1}),'HideProps':('(',{0}),
 'ShowProps':('(',{0}),'RestoreHealth':('(',{0}),'AddTo':('(',{1}),'RemoveFrom':('(',{1}),'PutInStasis':('(',{1}),'ReleaseFromStasis':('(',{0}),'MoveTo':('(',{3}),'TeleportTo':('[',{2}),'Activate':('(',{0,1}),
 'MakeRotationFromYawPitchRollDegrees':('(',{3}),'GetYawPitchRollDegrees':('(',{0}),'GetLocalForward':('(',{0}),'MakeUnitVector':('[',{0}),'GetViewLocation':('(',{0}),'GetViewRotation':('(',{0}),
 'TurnOn':('(',{0}),'TurnOff':('(',{0}),'GetRandomFloat':('(',{2}),'Mod':('[',{2}),'Sin':('(',{1}),'ArcTan':('(',{2}),'RadiansToDegrees':('(',{1}),'SetOpacity':('(',{1}),'Attach':('(',{1}),'DetachFromAll':('(',{0}),
 'DamagedEvent':('(',{0}),'EliminatedEvent':('(',{0}),'Await':('(',{0}),'Signal':('(',{0}),'Cancel':('(',{0}),
 # Spielraum und Figur
 'GetPlayspace':('(',{0}),'PlayerAddedEvent':('(',{0}),'PlayerRemovedEvent':('(',{0}),'GetPlayers':('(',{0}),
 'GetFortCharacter':('[',{0}),'IsActive':('[',{0}),'GetAgent':('[',{0}),'GetInstigatorAgent':('[',{0}),
 'GetTransform':('(',{0}),'SetVulnerability':('(',{1}),'Damage':('(',{1}),'GetShield':('(',{0}),
 'GetMaxShield':('(',{0}),'SetShield':('(',{1}),'GetHealth':('(',{0}),'GetMaxHealth':('(',{0}),'SetHealth':('(',{1}),
 # Oberflaeche
 'GetPlayerUI':('[',{1}),'AddWidget':('(',{1,2}),'SetVisibility':('(',{1}),'SetText':('(',{1}),'SetImage':('(',{1}),
 # Standardbibliothek
 'Sleep':('(',{1}),'Print':('(',{1}),'GetRandomInt':('(',{2}),'Clamp':('(',{3}),'Min':('(',{2}),'Max':('(',{2}),
 'Floor':('[',{1}),'Distance':('(',{2}),'DistanceXY':('(',{2}),'GetSimulationElapsedTime':('(',{0}),'player':('[',{1}),
 'event':('(',{0}),
}
MITGLIEDER = set('''InteractedWithEvent PressedEvent Length Translation X Y Z Instigator EliminatingCharacter Center Left Right
 Top Bottom Fill Vertical Horizontal Visible Collapsed DamagedEvent'''.split())
WOERTER = set('''using class enum array map option logic if then else for loop break return race sync block spawn case set var not and or
 true false void int float string logic message agent player texture weak_map module Self where tuple computes transacts decides
 suspends override localizes final persistable unique editable
 creative_device button_device item_granter_device prop_manipulator_device barrier_device audio_player_device player_marker_device
 input_trigger_device end_game_device creative_prop gameplay_camera_fixed_point_device customizable_light_device stasis_args rotation AllowTurning AllowFalling AllowEmotes Rotation NamedColors Red ZOrder kapitel block Inf transform Huette Kammern Schacht Flucht Flugzeug Wald Stollen Halle Hoehle Ende enum fort_character elimination_result damage_result event
 text_block texture_block color_block stack_box stack_box_slot overlay overlay_slot canvas canvas_slot margin anchors vector2 vector3
 widget_visibility orientation horizontal_alignment vertical_alignment text_justification White Black Gold Memes
 DefaultTextColor DefaultJustification DefaultColor DefaultOpacity DefaultImage DefaultDesiredSize Slots Orientation Widget Padding
 HorizontalAlignment VerticalAlignment Anchors Offsets Alignment SizeToContent Minimum Maximum'''.split())

def ohne_kommentar_und_text(z):
    """Strings leeren, aber Ausdruecke in {} behalten."""
    aus, i, tiefe, imtext, extra = '', 0, 0, False, []
    while i < len(z):
        c = z[i]
        if imtext:
            if c == '{':
                j = i + 1; t = 1
                while t: t += {'{':1,'}':-1}.get(z[j],0); j += 1
                extra.append(z[i+1:j-1]); i = j; continue
            if c == '"': imtext = False; aus += '""'
        elif c == '"': imtext = True
        elif c == '#': break
        else: aus += c
        i += 1
    if imtext: raise ValueError('Text nicht geschlossen')
    return aus, extra

def argumente(s, start):
    paare={'(':')','[':']','{':'}'}; st=[]; n=0; inhalt=False
    for k in range(start, len(s)):
        c=s[k]
        if c in paare: st.append(paare[c]); inhalt |= k>start
        elif c in ')]}':
            if st.pop()!=c: return None
            if not st: return n+1 if inhalt else 0
        elif c==',' and len(st)==1: n+=1
        elif not c.isspace(): inhalt=True
    return None

dateien = {os.path.basename(f): open(f, encoding='utf-8').read() for f in sorted(glob.glob(HIER+'/../verse/*.verse'))}
definiert, fehlbar, stellig, global_namen, mitglieder = set(), {}, {}, set(), {}
for name, text in dateien.items():
    klasse=None
    for z in text.split('\n'):
        k=ohne_kommentar_und_text(z)[0]
        if m:=re.match(r'^(\w+)\s*(<\w+>)*\s*:=\s*class',k): klasse=m[1]; mitglieder[klasse]=set()
        elif re.match(r'^\S',k): klasse=None
        for m in re.finditer(r'\b(\w+)\s*(?:<\w+>)*\s*(?::=|:(?=[\[\w?]))',k): definiert.add(m[1])
        m=re.match(r'^( {0,4})(?:var )?(\w+)((?:<\w+>)*)(\()?',k)
        if m and (m[1]=='' or len(m[1])==4) and re.search(r':',k) and m[2] not in ('if','else','for','using','loop','case'):
            if m[1] and klasse: mitglieder[klasse].add(m[2])
            elif not m[1]: global_namen.add(m[2])
            definiert.add(m[2])
            if m[4]:
                n=argumente(k,m.end()-1); stellig[m[2]]=n
                fehlbar[m[2]]='<decides>' in k
        for m in re.finditer(r'\((\w+) (?:->|:)|(\w+) (?:->|:) ',k):
            definiert.update(x for x in m.groups() if x)
        if klasse is None and re.match(r'^    (\w+)$',k): definiert.add(k.strip())

for name, text in dateien.items():
    if '\t' in text: fehler.append(f'{name}: enthaelt Tabs')
    tiefe=[]; klasse=None; vorher=0; oeffnet=False
    for nr, z in enumerate(text.split('\n'),1):
        ort=f'{name}:{nr}'
        try: k,extra=ohne_kommentar_und_text(z)
        except ValueError as e: fehler.append(f'{ort}: {e}'); continue
        if not k.strip(): continue
        ein=len(k)-len(k.lstrip())
        if ein%4: fehler.append(f'{ort}: Einrueckung {ein}')
        if ein>vorher and not oeffnet: fehler.append(f'{ort}: unerwartet eingerueckt')
        if oeffnet and ein<=vorher and not vorzeile_leer_ok: fehler.append(f'{ort}: Block fehlt')
        vorher=ein; st=k.rstrip(); oeffnet=st.endswith((':','=','=>')); vorzeile_leer_ok=False
        if m:=re.match(r'^(\w+)\s*(?:<\w+>)*\s*:=\s*class',k): klasse=m[1]
        elif re.match(r'^\S',k): klasse=None
        for teil in [k]+extra:
            t=teil.replace('""','0')
            st=[]
            for c in t:
                if c in '([{': st.append(c)
                elif c in ')]}':
                    if not st or '([{'.index(st.pop())!=')]}'.index(c): fehler.append(f'{ort}: Klammern'); break
            if st: fehler.append(f'{ort}: Klammer offen')
            if t.lstrip().startswith('using'): continue
            ohne=re.sub(r'<\w+>','',t)
            for m in re.finditer(r'(\.)?\b([A-Za-z_]\w*)\b',ohne):
                w=m[2]
                if w not in definiert|WOERTER|MITGLIEDER|set(API) and not w.startswith('T_Meme_') and w!='_':
                    fehler.append(f'{ort}: unbekannter Name {w}')
            istdef=re.match(r'^\s*\w+(<\w+>)*\(.*\)(<\w+>)*:[\[\]\w?]+ =',t) or re.match(r'^\s*\w+<\w+>.*\(\)',t)
            for m in re.finditer(r'\b(\w+)([\(\[])',re.sub(r'(<\w+>)+','',t)):
                w,kl=m[1],m[2]; rein=re.sub(r'(<\w+>)+','',t)
                if istdef and rein[:m.start()].strip()=='': continue
                if w in API and not(w=='DamagedEvent' and kl!='('):
                    art,zahl=API[w]; n=argumente(rein,m.end()-1)
                    if kl!=art: fehler.append(f'{ort}: {w} braucht {art}')
                    elif n not in zahl: fehler.append(f'{ort}: {w} mit {n} Argumenten')
                elif w in fehlbar:
                    n=argumente(rein,m.end()-1)
                    if (kl=='[')!=fehlbar[w]: fehler.append(f'{ort}: {w} falsche Klammerart')
                    elif n!=stellig[w]: fehler.append(f'{ort}: {w} mit {n} statt {stellig[w]} Argumenten')
        # Schatten: lokale Namen und Parameter duerfen kein Mitglied oder globaler Name sein
        if klasse and ein>=4:
            lokale=[]
            if ein==4 and (m:=re.match(r'^\s*\w+(?:<\w+>)*\((.*)\)(?:<\w+>)*:',k)): lokale=re.findall(r'(\w+):',m[1])
            elif ein>=8:
                if m:=re.match(r'^\s*(?:var )?(\w+)(?::[\[\]\w?]+ =| := )',k): lokale=[m[1]]
                lokale+=re.findall(r'for \((\w+)',k)+re.findall(r'if \((\w+) :=',k)
                if re.match(r'^\s*(Slots|Orientation|Anchors|Offsets|Alignment|SizeToContent|ZOrder|Widget|HorizontalAlignment|VerticalAlignment) := ',k) or klasse and re.match(r'^            (\w+) := (Self\.\1|1)$',k) or 'MemeBild := texture_block' in k: lokale=[]
            for l in lokale:
                if l in mitglieder[klasse]|global_namen: fehler.append(f'{ort}: {l} verdeckt einen anderen Namen')
print('\n'.join(fehler) or 'Verse-Pruefung: keine Fehler'); sys.exit(bool(fehler))

"""Liest die fertigen FBX wieder ein und prueft: Startpunkte haben Boden, Laufwege sind frei, Knoepfe erreichbar,
Laufpunkte im Verse-Code passen zum Modell."""
import bpy,os,re,csv,math,sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
H=os.path.dirname(os.path.abspath(__file__))+'/..'; bpy.ops.wm.read_factory_settings(use_empty=True); f=[]; B={}
def lade(w):
    vor=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f'{H}/assets/Meshes/Ort_{w}.fbx'); vs,ps=[],[]
    for o in set(bpy.data.objects)-vor:
        if o.type!='MESH' or 'Flammen' in o.name or 'Vorhang' in o.name: continue
        n=len(vs); vs+=[o.matrix_world@v.co for v in o.data.vertices]; ps+=[[n+i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(vs,ps)
Z=['flug','wald','stollen','halle','hoehle','huette','kammern','schacht']; B=[lade(w) for w in Z]
def boden(z,x,y,h): t=B[z].ray_cast(V((x,y+z*100,h)),V((0,0,-1)),12); return t[0].z if t[0] else None
def frei(z,x,y,h0,r=.32):
    """Spieler (Radius r) passt aufrecht hin: vom Bauch 8 Richtungen und Kopf"""
    p=V((x,y+z*100,h0+1.0)); 
    for k in range(8):
        for dz in(-.35,.55):
            t=B[z].ray_cast(p+V((0,0,dz)),V((math.cos(k*math.pi/4),math.sin(k*math.pi/4),0)),r)
            if t[0]: return False
    return B[z].ray_cast(p,V((0,0,1)),.85)[0] is None
def weg(z,pts,name,hoch=1.6,r=.32):
    schlecht=0; n=0; vh=None
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        s=max(1,int(math.dist((x0,y0),(x1,y1))/.25))
        for i in range(s):
            x,y=x0+(x1-x0)*i/s,y0+(y1-y0)*i/s; b=boden(z,x,y,(vh if vh is not None else 0)+hoch); n+=1
            if b is None: schlecht+=1; continue
            if not frei(z,x,y,b,r) or (vh is not None and b-vh>.45): schlecht+=1
            vh=b
    print(f'{name}: {n} Punkte, {schlecht} blockiert'); 
    if schlecht: f.append(f'{name}: {schlecht} von {n} blockiert')
c=open(H+'/verse/reihe13_spiel_device.verse',encoding='utf-8').read(); m=lambda x:1.1*math.sin(x*.17)
start={0:[(p*1.4-2.1,-12,1.0) for p in range(4)],1:[(-5+p*.5,-2.5+p*.9-1.35,1.6) for p in range(4)],2:[(.9+p*.7,.3,1.1) for p in range(4)],3:[(1.0,p*.9-1.35,1.0) for p in range(4)],4:[(-8.4,p*.9-1.35,1.6) for p in range(4)],5:[(x,p*.9-1.35,1.2) for x in(-14,4.4) for p in range(4)],6:[(.7+p*.7,0,1) for p in range(4)]+[(22-p*.7,0,1) for p in range(4)],7:[(1+p%2*.9,-1.9+p*.3,1) for p in range(4)]}
start[1]+=[(-7.2+p*.5,.4+(p*.9-1.35)*.5,1.4) for p in range(4)]+[(18-p*.7,.4,1.2) for p in range(4)]; start[2]+=[(16.8-p*.7,m(16.8-p*.7),1.04) for p in range(4)]
for z,l in start.items():
    for i,(x,y,h) in enumerate(l):
        b=boden(z,x,y,h)
        if b is None or not -.5<h-b<2.2: f.append(f'Start {Z[z]} {i}: Boden {b} bei Hoehe {h}')
        elif not frei(z,x,y,b): f.append(f'Start {Z[z]} {i} steckt fest')
weg(2,[(x*.5,m(x*.5)) for x in range(2,42)],'Stollen bis zum Ende')
def punkte(name):
    q=re.search(name+r'\(\):\[\]vector3 =\n\s+array\{(.*)\}',c)[1]; return [tuple(map(float,p.split(','))) for p in re.findall(r'Ort\(([^)]*)\)',q)]
for n in('RundeHalle','RundeHuette','RundeSchacht','FluchtKammern','FluchtWald'):
    p=punkte(n); z=int(p[0][0]); l=[(x,y) for _,x,y,_ in p]; weg(z,l+([l[0]] if n.startswith('Runde') else []),'Weg des Wesens: '+n,1.2)
    for _,x,y,h in p:
        b=boden(z,x,y,h+1.2)
        if b is None or abs(b-h)>.25: f.append(f'{n}: Hoehe {h} bei {x},{y}, Boden {b}')
weg(5,[(-14,0),(-2,0),(.6,0),(1.6,-.2),(2.2,.1),(4.4,.0),(5.0,1.3),(6.3,1.3),(7.2,.6)],'Forsthaus: Weg bis ins Schlafzimmer',1.2)
weg(5,[(-1.8,0),(-1.8,5.2),(3,6.9),(4.2,8.4)],'Forsthaus: Haus bis Generator',1.2)
weg(6,[(1,0),(28.2,0)],'Schlafkammern: Gang',1.2)
for a in(5.25,13.25,21.25):
    for q in(1,-1): weg(6,[(a,0),(a,q*2.5)],f'Schlafkammern: Raum bei {a} {"links" if q>0 else "rechts"}',1.2)
weg(1,[(-5,-2.5),(-6.5,-1),(-8,.4)],'Wald: Wrack bis Wegweiser')
weg(3,[(1,0),(25.4,0)],'Halle Mittelgang',1.2)
weg(1,[(-5,-2.5),(1,-2.8),(6,-2.6),(7.4,-2.3),(10,-1),(13,.8),(16,.5),(21.5,.4),(25.2,.4)],'Wald: Wrack bis Eingang')
weg(4,[(-8.4,0),(-6,0),(-3.6,0)],'Hoehle: Start bis Mia')
# Vom Startpunkt aus loslaufen: alles einfaerben, was zu Fuss erreichbar ist (Raster 25 cm)
def flut(z,x,y,h):
    i0=(round(x*4),round(y*4)); b=boden(z,i0[0]/4,i0[1]/4,h); da={i0:b}; q=[i0]
    for i,j in q:
        for di,dj in((1,0),(-1,0),(0,1),(0,-1)):
            k=(i+di,j+dj)
            if k in da or abs(k[0])>140 or abs(k[1])>100: continue
            b=boden(z,k[0]/4,k[1]/4,da[(i,j)]+.6)
            if b is None or abs(b-da[(i,j)])>.45 or not frei(z,k[0]/4,k[1]/4,b): continue
            da[k]=b; q.append(k)
    return da
L={}; nah=lambda z,x,y,h,r=1.45:any(math.hypot(i/4-x,j/4-y)<r and -.3<h-b<2.0 for (i,j),b in L[z].items())
for z in range(1,8): L[z]=flut(z,*start[z][1]); print(f'{Z[z]}: {len(L[z])/16:.0f} Quadratmeter begehbar')
n=0
for g in csv.DictReader(open(H+'/geraete.csv',encoding='utf-8')):
    if g['Typ']!='Button': continue
    x,y,h=int(g['X'])/100,-int(g['Y'])/100,int(g['Z'])/100; z=round(y/100); n+=1
    if not nah(z,x,y-z*100,h): f.append(f"{g['Name']} vom Start aus nicht erreichbar")
print(n,'Knoepfe geprueft')
for z,x,y in((1,-8,.4),(1,23.4,.4),(5,-13,0),(2,21,m(21)),(6,28.2,0),(3,25.4,0),(4,-3.6,0)):
    if not nah(z,x,y,boden(z,x,y,1.6) or 0,.6): f.append(f'Ziel in {Z[z]} bei {x},{y} nicht erreichbar')
print('\n'.join(f) or 'Karte: keine Fehler'); sys.exit(bool(f))

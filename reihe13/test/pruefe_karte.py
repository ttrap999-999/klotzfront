"""Liest die fertigen FBX wieder ein und prueft: Startpunkte haben Boden, Laufwege sind frei, Knoepfe erreichbar,
Laufpunkte im Verse-Code passen zum Modell."""
import bpy,os,re,csv,math,sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
H=os.path.dirname(os.path.abspath(__file__))+'/..'; bpy.ops.wm.read_factory_settings(use_empty=True); f=[]; B={}
def lade(w):
    vor=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f'{H}/assets/Meshes/Ort_{w}.fbx'); vs,ps=[],[]
    for o in set(bpy.data.objects)-vor:
        if o.type!='MESH' or 'Flammen' in o.name: continue
        n=len(vs); vs+=[o.matrix_world@v.co for v in o.data.vertices]; ps+=[[n+i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(vs,ps)
Z=['flug','wald','stollen','halle','hoehle']; B=[lade(w) for w in Z]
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
start={0:[(p*1.4-2.1,-12,1.0) for p in range(4)],1:[(-5+p*.5,-2.5+p*.9-1.35,1.6) for p in range(4)],2:[(.9+p*.7,.3,1.1) for p in range(4)],3:[(1.0,p*.9-1.35,1.0) for p in range(4)],4:[(-8.4,p*.9-1.35,1.6) for p in range(4)]}
for z,l in start.items():
    for i,(x,y,h) in enumerate(l):
        b=boden(z,x,y,h)
        if b is None or not -.5<h-b<2.2: f.append(f'Start {Z[z]} {i}: Boden {b} bei Hoehe {h}')
        elif not frei(z,x,y,b): f.append(f'Start {Z[z]} {i} steckt fest')
weg(2,[(x*.5,m(x*.5)) for x in range(2,42)],'Stollen bis zum Ende')
wx=[float(q) for q in re.search(r'WegX:\[\]float = array\{(.*?)\}',c)[1].split(',')]; wy=[float(q) for q in re.search(r'WegY:\[\]float = array\{(.*?)\}',c)[1].split(',')]; assert len(wx)==len(wy)
weg(3,list(zip(wx,wy))+[(wx[0],wy[0])],'Runde des Wesens in der Halle',1.2)
weg(3,[(1,0),(25.4,0)],'Halle Mittelgang',1.2)
weg(1,[(-5,-2.5),(1,-2.8),(6,-2.6),(7.4,-2.3),(10,-1),(13,.8),(16,.5),(21.5,.4),(25.2,.4)],'Wald: Wrack bis Eingang')
weg(4,[(-8.4,0),(-6,0),(-3.6,0)],'Hoehle: Start bis Mia')
for g in csv.DictReader(open(H+'/geraete.csv',encoding='utf-8')):
    if g['Typ']!='Button': continue
    x,y,h=int(g['X'])/100,-int(g['Y'])/100,int(g['Z'])/100; z=round(y/100); y-=z*100; ok=False
    for k in range(16):
        for r in(.6,.9,1.2):
            px,py=x+r*math.cos(k*math.pi/8),y+r*math.sin(k*math.pi/8); b=boden(z,px,py,h+.5)
            if b is not None and abs(h-b)<1.9 and frei(z,px,py,b): ok=True
    if not ok: f.append(f"{g['Name']} nicht erreichbar")
print('\n'.join(f) or 'Karte: keine Fehler'); sys.exit(bool(f))

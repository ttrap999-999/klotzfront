"""Baut alle Orte in ihre Weltposition und schreibt FBX + geraete.csv. Aufruf je Ort: export.py flug|wald|stollen|halle|hoehle|props|geraete"""
from orte import *
import csv
ZONE={'flug':0,'wald':1,'stollen':2,'halle':3,'hoehle':4}; AUS=H+'/../assets/Meshes'
ZIEL={'Bank':2200,'Koffer':420,'Baum':3800,'Regal':900,'Lampe':900,'Stein':260,'Block':700,'Sockel':400,'Felsen':600}
def duenner(o,n):
    t=sum(len(p.vertices)-2 for p in o.data.polygons)
    if t<=n*1.1: return
    alt=o.data; m=o.modifiers.new('d','DECIMATE'); m.ratio=n/t; dg=bpy.context.evaluated_depsgraph_get(); dg.update(); neu_=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear()
    for q in bpy.context.scene.objects:
        if q.type=='MESH' and q.data==alt: q.data=neu_
def fbx(datei,os_):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in os_]
    bpy.ops.export_scene.fbx(filepath=f'{AUS}/{datei}.fbx',use_selection=True,object_types={'MESH'},mesh_smooth_type='FACE',add_leaf_bones=False,bake_anim=False,path_mode='STRIP')
    n=sum(len(p.vertices)-2 for o in os_ for p in o.data.polygons); print(f'EXPORT {datei}: {len(os_)} Meshes, {n} Dreiecke, {os.path.getsize(AUS+"/"+datei+".fbx")/1e6:.1f} MB, Slots max {max(len(o.data.materials) for o in os_)}')
def ort(w):
    if w=='flug':
        szene(False)                      # dunkler Warteraum: hier stehen die Spieler, waehrend die Kamera im Sitz 13B zeigt
        verbinde('SM_Flug_Warteraum',[kasten('W',g_,'PlastikDunkel',o_,f=0) for g_,o_ in(((8,5,.2),(0,-12,-.1)),((8,5,.2),(0,-12,3.1)),((8,.2,3.2),(0,-9.5,1.5)),((8,.2,3.2),(0,-14.5,1.5)),((.2,5,3.2),(-4,-12,1.5)),((.2,5,3.2),(4,-12,1.5)))])
    if w=='wald': wrack()
    if w=='halle': kofferhalle()
    if w=='hoehle':
        hoehle(); lampe((-4.9,-1.7,.45),True); t=[]
        for i in range(26): o=fels('Stein',rr(.8,1.7),'Klippe',300+i,teil=3); a_=rr(-1.3,1.3); o.location=(-12.3+rr(-.5,.5),a_*2.4,rr(0,3)); t.append(o)
    if w=='stollen':
        m=stollen()
        for x,s in((2.7,-.75),(8.5,.8),(15.2,-.8)): lampe((x,m(x)+s,.17),True)
        for e,x in((0,-.5),(1,22.6)):           # Enden mit Geroell verschliessen
            for i in range(26): o=fels('Stein',rr(.6,1.0),'Fels',400+e*40+i,teil=3); o.location=(x+rr(-.3,.3),m(x)+rr(-1.9,1.9),rr(0,2.9))
    bpy.context.view_layer.update(); A=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.location.z>-20 and not o.name.startswith(('SM_Flug_Bank_Vorlage','Nebel','FX_')) and not o.hide_render]
    fe=[o for o in bpy.context.scene.objects if o.name.startswith('FX_Feuer')]
    if w=='wald': A=[o for o in A if not(o.name.startswith('SM_Baum') and o.location.x>58)]
    ges=set()
    for o in A:
        if o.data in ges: continue
        ges.add(o.data); n=o.data.name+o.name
        for k,z in ZIEL.items():
            if k in o.name: duenner(o,1400 if k=='Bank' and w=='hoehle' else z); break
    G={}
    for o in A:
        n=o.name.split('.')[0]
        if 'Baum' in n: g=f'SM_Wald_Baeume_{int(o.location.x>10)}{int(o.location.y>0)}'
        elif 'Koffer' in n: g=f'SM_{w}_Koffer_{int(o.location.x//9)}'
        elif 'Bank' in n: g=f'SM_{w}_Baenke_{int(o.location.x>0)}{int(o.location.y>0)}'
        elif n.startswith(('SM_Flug_Seite','SM_Flug_Kabine','SM_Flug_Warteraum','SM_Wald','SM_Wrack','SM_Stollen','SM_Halle_Bau','SM_Hoehle')): g=n
        elif n in('Stein','Block','Sockel'): g=f'SM_{w}_Steine'
        else: g=f'SM_{w}_Details'
        G.setdefault(g,[]).append(o)
    fertig_=[]
    for g,l in G.items():
        o=verbinde(g,l); o.data.transform(Matrix.Translation((0,ZONE[w]*100,0))); fertig_.append(o)
    if fe: o=verbinde('SM_Wald_Flammen',fe); o.data.transform(Matrix.Translation((0,100,0))); fertig_.append(o)
    fbx('Ort_'+w,fertig_)
def props():
    L=[]
    for p,n in(('steht','SM_Prop_Wesen_Steht'),('greift','SM_Prop_Wesen_Greift')): o=wesen(p)[0]; o.data=o.data.copy(); o.data.transform(Matrix.Scale(.86 if p=='steht' else 1,4)); duenner(o,26000); o.name=n; L.append(o)
    for n,a in(('SM_Prop_Mia_Sitzt',(True,-.95,False)),('SM_Prop_Mia_Starrt',(True,-1.05,True)),('SM_Prop_Mia_Steht',(False,0,True))): o=verbinde(n,mia(*a)); duenner(o,22000); L.append(o)
    o=hase(); duenner(o,7000); o.name='SM_Prop_Hase'; L.append(o)
    t=[kasten('T',(.12,2.6,2.6),'Rost',(0,0,1.3),(0,0,0),.02,2)]+[kasten('R',(.18,2.6,.09),'Rost',(0,0,.3+i*.5),(0,0,0),.01,1) for i in range(5)]+[schrift('13',.9,(-.10,0,1.5),(pi/2,0,-pi/2),'Tuch')]; L.append(verbinde('SM_Prop_Tor',t))
    L.append(verbinde('SM_Prop_Sicherung',[rohr('S',[(0,0,0),(0,0,.16)],.035,'Tuch',16)]+[rohr('K',[(0,0,z),(0,0,z+.035)],.040,'Gold_',16) for z in(-.005,.13)]))
    c=gitter('SM_Prop_Fetzen',14,14,lambda u,v:((u-.5)*.42*(1+.3*math.sin(v*11)),(v-.5)*.34*(1+.3*math.sin(u*9)),.05*noise.noise(V((u*4,v*4,3)))+.05),'Regenjacke'); mod(c,'SOLIDIFY',thickness=.006); anwenden(c); L.append(c)
    L.append(verbinde('SM_Prop_Bordkarte',[kasten('B',(.20,.085,.003),'Papier',(0,0,.01),f=0),kasten('B2',(.20,.02,.0035),'Streifen',(0,.03,.0101),f=0),schrift('13A',.034,(-.04,-.012,.0122),(0,0,0))]))
    L.append(verbinde('SM_Prop_Liste',[kasten('B',(.012,.24,.33),'Bretter',(0,0,0),f=.003),kasten('P',(.004,.21,.29),'Papier',(.009,0,-.01),f=0)]+[kasten('Z',(.001,.16 if i%4 else .10,.007),'Schrift',(.0118,.0,.10-i*.021),f=0) for i in range(11)]))
    L.append(verbinde('SM_Prop_Sicherungskasten',[kasten('B',(.14,.5,.7),'Rost',(0,0,0),f=.015)]+[kasten('L',(.03,.09,.24),'PlastikDunkel',(-.075,(i-1)*.14,.05),f=.005) for i in range(3)]))
    fbx('Props',L)
def geraete():
    b=boden_hoehe; m=lambda x:1.1*math.sin(x*.17); G=[]
    def g(n,typ,z,x,y,h,dr=0): G.append(dict(Name=n,Typ=typ,X=round(x*100),Y=round(-(y+z*100)*100),Z=round(h*100),Drehung=round(-dr)%360))
    g('Reihe13_Steuerung','reihe13_spiel_device (Verse)',0,0,0,0)
    for i in range(4): g(f'Start_{i+1}','Player Spawn Pad',0,i*1.4-2.1,-12,.02)
    for n,x,y,h,dr,z in(('Knopf_0_Jacke',7.6,-3.2,None,180,1),('Knopf_1_Bordkarte',2.6,-2.6,None,180,1),('Knopf_2_Hase',13.5,1.6,None,180,1),('Knopf_3_Sicherung',5.0,5.72,1.32,-90,3),('Knopf_4_Sicherung',21.5,-5.72,1.32,90,3),('Knopf_5_Sicherung',12.0,-2.12,1.32,90,3),('Knopf_6_Liste',.06,2.6,1.35,0,3),('Knopf_7_Kasten',25.9,2.3,1.25,180,3),('Knopf_8_Loslassen',-2.7,1.0,1.15,180,4),('Knopf_9_Mitnehmen',-2.7,-1.0,1.15,180,4)):
        g(n,'Button',z,x,y,h if h else b(x,y)+.45,dr)
    P=(('Fetzen',1,7.6,-3.2,None,40),('Bordkarte',1,2.6,-2.6,None,70),('Sicherung',3,5.3,5.95,1.23,0),('Sicherung',3,21.8,-5.95,1.23,0),('Sicherung',3,12.3,-2.35,1.23,0),('Liste',3,.03,2.9,1.5,0),('Sicherungskasten',3,25.95,2.75,1.5,0),('Tor',3,26.0,0,.02,0))
    for n,z,x,y,h,dr in P: g(f'SM_Prop_{n}',('Prop (Tor)' if n=='Tor' else 'Deko-Mesh'),z,x,y,h if h else b(x,y)+.03,dr)
    for i,n in enumerate(('Wesen_Steht','Wesen_Greift','Mia_Sitzt','Mia_Starrt','Mia_Steht','Hase')): g(f'SM_Prop_{n}','Figur (Prop)',0,i*2-5,-30,-5)
    g('Flug_Kamera','Fixed Point Camera',0,-.17,.86,1.20,59); g('Ich_Sicht','First Person Camera',0,-2,-6,1); g('Taschenlampe','Item Granter',0,0,-6,1); g('Runden_Ende','End Game',0,1,-6,1)
    for i,x in enumerate((-2,0,2)): g(f'Licht_Flug_{i+1}','Customizable Light (Punkt, warm)',0,x,0,2.02)
    for i,x in enumerate((-.6,1.0)): g(f'Licht_Feuer_{i+1}','Customizable Light (Punkt, orange)',0,x,1.62,1.1)
    for i,x in enumerate((2.7,8.5,15.2)): g(f'Licht_Stollen_{i+1}','Customizable Light (Punkt, orange)',2,x,m(x)+(-.6,.65,-.65)[i],.40)
    for i in range(3): g(f'Licht_Halle_{i+1}','Customizable Light (Punkt, kaltweiß)',3,(3.5,12.9,22.3)[i],0,3.95)
    for i,(x,y) in enumerate(((3.6,.9),(10.8,6.4),(12.6,-4.6))): g(f'Licht_Wrack_{i+1}','Customizable Light (Punkt, orange)',1,x,y,b(x,y)+1.2)
    g('Licht_Eingang','Customizable Light (Punkt, orange)',1,25.2,.4,b(23,.4)+1.4); g('Licht_Strahl','Customizable Light (Spot, türkis)',4,0,0,15)
    for i,n in enumerate(('Schrei_1','Schrei_2','Schrei_3','Schrei_4','Fluestern','Herz','Knarren','Motor','Absturz','Gong','Fund')): g('Ton_'+n,'Audio Player (für einen Spieler)',0,i-5,-8,1)
    g('Ton_Wind','Audio Player (Dauerton am Ort)',1,8,0,4)
    for z,x in((2,11),(3,13),(4,0)): g(f'Ton_Tiefe_{z-1}','Audio Player (Dauerton am Ort)',z,x,0,2)
    with open(H+'/../geraete.csv','w',newline='',encoding='utf-8') as d: w=csv.DictWriter(d,list(G[0])); w.writeheader(); w.writerows(G)
    print(len(G),'Geraete'); print('Boden:',{k:round(b(*k),2) for k in((13.5,1.6),(21.5,.4),(23,.4),(16.5,5.2),(-5,-2.5),(-3.5,-1.2))})
if __name__=='__main__':
    mat('Gold_',None,(.75,.5,.15),r=.3,m=.8); w=sys.argv[1]
    props() if w=='props' else geraete() if w=='geraete' else ort(w)

"""Spielt die Map aus der Ich-Sicht nach (Vorschau aus Blender, kein Fortnite). film.py <szene> <teil> <teile>
Orte, Figuren-Positionen und Reihenfolge entsprechen dem Verse-Code."""
from orte import *
import time
FPS=int(os.environ.get('FPS','12')); ZIEL=os.environ['FILM']; W=sys.argv[1]; TEIL,TEILE=int(sys.argv[2]),int(sys.argv[3]); B_,H_=map(int,os.environ.get('GR','640x360').split('x'))
S_=bpy.context.scene; hin=V((0,0,-60))
def glatt(t): t=max(0,min(1,t)); return t*t*(3-2*t)
def pfad(p,t):
    """p = [(Zeit, Punkt)], weich dazwischen"""
    if t<=p[0][0]: return V(p[0][1])
    for (a,x),(b,y) in zip(p,p[1:]):
        if t<=b: return V(x).lerp(V(y),glatt((t-a)/(b-a)))
    return V(p[-1][1])
def setze(t,ort,dreh=0,kipp=0):
    M=Matrix.Translation(ort)@Matrix.Rotation(dreh,4,'Z')@Matrix.Rotation(kipp,4,'Y')
    for o in t: o.matrix_world=M
def gruppe(l,s=1):
    """Ursprung auf 0, damit die Gruppe frei gesetzt werden kann"""
    bpy.context.view_layer.update()
    for o in l: o.data=o.data.copy(); o.data.transform(Matrix.Scale(s,4)@o.matrix_world); o.matrix_world=Matrix.Identity(4)
    return l
weg_=lambda t:setze(t,hin)
cd=bpy.data.cameras.new('k'); cam=bpy.data.objects.new('k',cd); S_.collection.objects.link(cam); S_.camera=cam; cd.clip_start=.02; cd.lens=19
def blick(pos,ziel,roll=0,geh=0,t=0):
    pos=V(pos)+V((0,.018*math.sin(t*4.6)*geh,.030*abs(math.sin(t*4.6))*geh)); ziel=V(ziel)+V((0,.03*noise.noise(V((t*.8,1,1))),.03*noise.noise(V((t*.8,5,1)))))
    M=Matrix.Translation(pos)@((ziel-pos).to_track_quat('-Z','Y').to_matrix().to_4x4())@Matrix.Rotation(roll+.006*math.sin(t*2.3)*geh,4,'Z'); cam.matrix_world=M; return M
def taschenlampe(w=140,winkel=46):
    l=licht('SPOT',(0,0,0),w,(.88,.95,1),.02,None,winkel,.55); o=verbinde('Lampe_Hand',[rohr('G',[(0,0,.10),(0,0,-.05),(0,0,-.07),(0,0,-.11)],[.016,.016,.024,.026],'PlastikDunkel',14),kasten('Daumen',(.022,.055,.03),'Kinderhaut',(-.012,.008,.03),(0,0,.3),.010,3)]+[rohr('Finger',[(.018,.012,z),(.024,-.006,z),(.008,-.022,z),(-.012,-.018,z)],.0105,'Kinderhaut',8) for z in(.0,.022,.044,.066)]+[rohr('Arm',[(.01,-.01,.05),(.05,-.06,.18),(.10,-.14,.42)],[.026,.032,.044],'Jeans',12)])
    def folge(M,an=1,zitter=0): o.matrix_world=M@Matrix.Translation((.17,-.135,-.36))@Matrix.Rotation(.10,4,'Y'); l.matrix_world=M@Matrix.Translation((.17,-.10,-.46))@Matrix.Rotation(-.02,4,'Y'); l.data.energy=w*an
    return folge
def feuerspiel(t):
    flammen_zeit(int(t*24))
    for i,(l,e) in enumerate(FL): l.data.energy=e*(1+.18*math.sin(t*12+i*2)+.12*math.sin(t*29+i))
mat('Taste',None,(.05,.5,.6),e=2)
exp_=.8; welt=(0,0,0); FX=[]; FL=[]
if W=='flug':
    D=17.0; szene(False); a=gruppe(mia(True,-.95)); b=gruppe(mia(True,-1.05,True)); h=hase((.13,1.42,.64),(0,-.12,-1.15)); au=MAT['Augapfel'].node_tree.nodes['Principled BSDF']; au.inputs['Emission Color'].default_value=(.9,.9,.8,1)
    warm=[licht('AREA',(-.02,1.33,1.52),2.6,(1,.80,.55),.05,(.05,1.40,.6))]+[licht('AREA',(x,0,2.09),3.2,(1,.78,.50),.9,(x,0,0)) for x in(-2,0,2)]; mond=licht('AREA',(.10,1.76,1.12),2.2,(.25,.45,1),.2,(.0,1.0,.8))
    rot=[licht('AREA',(.75,1.68,1.15),5,(1,.22,.03),.24,(-.1,1.0,.95)),licht('AREA',(-.75,1.68,1.15),2,(1,.22,.03),.24,(-.2,.6,.9)),licht('AREA',(.16,1.66,1.05),1,(1,.25,.04),.2,(-.1,1.5,.9))]; kalt=licht('SPOT',(.30,.60,.72),1.6,(.62,.80,1),.02,(-.10,1.45,1.03),30)
    E0=[(l,l.data.energy) for l in warm+rot+[mond,kalt]]; band=[MAT[n].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'] for n in('LampeWarm','Anschnallen')]
    def bildzeit(t):
        fl=t>9 and t<11 and (int(t*9)%3!=0); aus=t>=11; an=0 if aus else (.12 if fl else 1); starr=t>=12.4; feuer=max(0,1+.35*math.sin(t*31)) if starr else 0
        for l,e in E0: l.data.energy=e*(feuer if l in rot+[kalt] else an if l is not mond else (.25 if aus else 1))
        band[0].default_value=1.6*an; band[1].default_value=6*an; au.inputs['Emission Strength'].default_value=1.2 if starr else 0
        s=(-.10,1.47,.51); (weg_(a),setze(b,s)) if starr else (weg_(b),setze(a,s))
        r=.035*max(0,t-14.2) if t>14.2 else 0; w=V([r*noise.noise(V((t*9,k,0))) for k in range(3)])
        blick(pfad([(0,(-.17,.86,1.20)),(5,(-.15,.87,1.20)),(12,(-.17,.86,1.20)),(12.9,(.10,.90,1.13))],t)+w,pfad([(0,(.9,.75,1.02)),(2.2,(.9,.75,1.02)),(4,(.22,1.52,.90)),(8.6,(.15,1.50,.95)),(9.6,(.8,.4,1.6)),(11.6,(.6,.6,1.3)),(12.35,(-.10,1.46,1.02))],t)+w*2,.05*noise.noise(V((t*.5,0,0)))+(.10*(t-14.2) if t>14.2 else 0),0,t)
if W=='wald':
    D=21.0; wrack(); FX=[o for o in S_.objects if o.name.startswith('FX_Feuer')]; FL=[(o,o.data.energy) for o in S_.objects if o.type=='LIGHT' and o.data.type=='POINT']
    licht('SUN',(0,0,20),.55,(.50,.68,1),.08,(9,6,0)); nebel(.022,(.55,.68,.82),(8,0,8),(90,80,22),.3); welt=(.022,.034,.050); f=gruppe(wesen('steht'),.86); m=gruppe(mia(False,0)); ha=hase((13.5,1.6,-.10),(0,0,2.97)); lampe_=taschenlampe(260); e=lambda x,y:boden_hoehe(x,y)+1.62
    P=[(0,(-4.6,-2.5)),(1.5,(-4.2,-2.5)),(7,(6.3,-2.6)),(10,(12.3,1.0)),(12,(12.6,1.0)),(14,(13.4,.6)),(20,(20.2,.45)),(21,(21.4,.4))]
    def bildzeit(t):
        feuerspiel(t); x,y,_=pfad([(a,(*p,0)) for a,p in P],t); tief=-1.1*(1-glatt(t/1.8)); z=pfad([(0,(3,.8,.9)),(3,(4,.9,1.3)),(6,(11,-1.0,1.0)),(8.4,(13.5,1.6,.1)),(10.6,(13.5,1.6,.05)),(11.4,(16.5,5.2,1.4)),(13.0,(16.5,5.2,1.4)),(14.5,(20,.6,1.4)),(21,(26,.4,1.5))],t)
        setze(f,(16.5,5.2,boden_hoehe(16.5,5.2)),3.97) if 11<t<12.7 else weg_(f); setze(m,(21.5,.4,.45),pi) if 14<t<16.4 else weg_(m)
        geh=1 if 1.8<t<9.6 or t>13.4 else .15; M=blick((x,y,e(x,y)+tief),z,.5*(1-glatt(t/1.6)),geh,t); lampe_(M,0 if t<1.9 or (2.0<t<2.1) else 1)
if W=='feuer':
    D=4.0; wrack(); FL=[(o,o.data.energy) for o in S_.objects if o.type=='LIGHT' and o.data.type=='POINT']; licht('SUN',(0,0,20),.55,(.50,.68,1),.08,(9,6,0)); nebel(.022,(.55,.68,.82),(8,0,8),(90,80,22),.3); welt=(.022,.034,.050); lampe_=taschenlampe(120)
    def bildzeit(t): feuerspiel(t); lampe_(blick(pfad([(0,(-1.6,-2.6,1.45)),(4,(1.0,-2.7,1.35))],t),pfad([(0,(4.2,1.2,1.0)),(4,(4.4,.8,.8))],t),0,1,t))
if W=='schreck2':
    D=9.4; hoehle(); a=gruppe(mia(True,0)); g=gruppe(wesen('greift')); nebel(.022,(.62,.82,.78),(0,0,6),(30,30,18),.4); K=[licht('SPOT',(0,0,19),42000,(.62,.90,.86),.5,(0,0,0),26,.5),licht('AREA',(0,0,10.5),700,(.35,.62,.62),7,(0,0,0)),licht('AREA',(8,0,3),260,(.25,.5,.5),5,(0,0,5))]; E0=[(l,l.data.energy) for l in K]; lampe_=taschenlampe(70,48); exp_=.7; gs=licht('POINT',(0,0,0),0,(.8,.95,1),.05); P0=V((-3.7,.25,1.92))
    def bildzeit(t):
        fl=1.5<t<2.5 and int(t*7)%2==0; aus=fl or 2.5<=t<3.4 or 6.0<=t<6.9 or t>=8.1; s=6.9<=t<8.1; nah=glatt((t-6.9)/.14)
        for l,e in E0: l.data.energy=e*(.02 if aus else .25 if s else 1)
        weg_(a) if t>=2.5 else setze(a,(-.02,.48,1.63),pi); w=V([(.05 if s else 0)*noise.noise(V((t*14,k_,3))) for k_ in range(3)])
        zi=pfad([(0,(0,.45,2.1)),(3.5,(0,.45,2.0)),(4.3,(0,2.6,2.3)),(5.2,(0,-2.2,2.2)),(5.9,(0,.2,2.0))],t)
        if s: r_=(zi-P0).normalized(); r_.z=0; r_.normalize(); setze(g,P0+r_*(1.22-.42*nah)-V((0,0,2.13)),math.atan2(r_.y,r_.x)+pi+.12*math.sin(t*30),.10); zi=P0+r_+V((0,0,.04)); gs.location=P0+V((0,0,.12)); gs.data.energy=5
        else: weg_(g); gs.data.energy=0
        lampe_(blick(P0+w,zi,.10*math.sin(t*26)*(1 if s else 0),.15,t),0 if t>=8.1 else .5 if s else .25 if aus else 1); cd.lens=22
if W=='stollen':
    D=17.5; m=stollen(); f=gruppe(wesen('steht'),.86); g=gruppe(wesen('greift')); nebel(.020,(.70,.78,.70),(11,0,1.5),(24,9,6),.3); lampe_=taschenlampe(300,50); mitte=lambda x:V((x,m(x),0))
    L=[lampe((x,m(x)+s,.17),True,24) for x,s in((2.7,-.75),(8.5,.8),(15.2,-.8))]; PL=[o for o in S_.objects if o.type=='LIGHT' and o.data.type=='POINT']; hinten=licht('AREA',(16,m(16),2.1),40,(.35,.65,.60),.6,(13,m(13),1.2)); gl=MAT['Lampenglas'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength']; gs=licht('POINT',(0,0,0),0,(.8,.95,1),.05)
    Z=[5.0,6.6,8.0,9.2]                     # vier Schritte: dunkel .5, dann naeher
    def bildzeit(t):
        x=pfad([(0,(1.0,0,0)),(4.8,(7.0,0,0)),(10.8,(7.2,0,0)),(14.6,(12.6,0,0)),(17.5,(12.7,0,0))],t).x; dunkel=any(a<t<a+.5 for a in Z) or 10.2<t<11.4; an=0 if dunkel else 1
        for l in PL: l.data.energy=24*an*(1+.1*math.sin(t*14))
        gl.default_value=16*an; hinten.data.energy=40*an; k=[i for i,a in enumerate(Z) if t>=a+.4]; q=19-2.6*k[-1] if k else 0
        setze(f,mitte(q)+V((0,0,.14)),pi+math.atan(.187*math.cos(q*.17))) if k and t<10.3 else weg_(f)
        p=mitte(x)+V((0,0,1.64)); zi=mitte(x+4.5)+V((0,0,1.35)); s=t>=14.7; nah=glatt((t-14.7)/.16); wa=.045 if s else 0
        if s and t<16.0: ri=(mitte(x+1)-mitte(x)).normalized(); setze(g,p+ri*(1.22-.42*nah)-V((0,0,2.13)),math.atan2(ri.y,ri.x)+pi+.12*math.sin(t*30),.10); zi=p+ri+V((0,0,.04)); gs.location=p+V((0,0,.12)); gs.data.energy=5
        else: weg_(g); gs.data.energy=0
        M=blick(p+V([wa*noise.noise(V((t*14,k_,3))) for k_ in range(3)]),zi,.10*math.sin(t*26)*(1 if s and t<16 else 0),1 if t<4.8 or 11.4<t<14.5 else .1,t); lampe_(M,0 if t>16 else .22 if dunkel else (.55 if s else 1))
if W=='halle':
    D=16.5; kofferhalle(); f=gruppe(wesen('steht'),.86); g=gruppe(wesen('greift')); nebel(.030,(.70,.85,.85),(13,0,2.6),(27,15.5,5.6),.3); lampe_=taschenlampe(110,50); AL=[(o,o.data.energy) for o in S_.objects if o.type=='LIGHT' and o.data.type=='AREA']; ro=MAT['Kaltlicht'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength']; gs=licht('POINT',(0,0,0),0,(.8,.95,1),.05); kasten('Knopf',(.10,.10,.10),'Taste',(12.0,-2.17,1.32),(0,0,0),.02,2); rohr('Sich',[(12.3,-2.35,1.23),(12.3,-2.35,1.40)],.035,'Tuch',14)
    def bildzeit(t):
        fl=(7.0<t<7.9 or 10.3<t<11.2) and int(t*8)%2==0; an=.05 if fl else 1
        for l,e in AL: l.data.energy=e*an
        ro.default_value=14*an; x,y,_=pfad([(0,(1.0,0,0)),(6.2,(11.2,-.9,0)),(9.2,(11.3,-.9,0)),(12.6,(9.2,-.1,0)),(16.5,(9.0,-.1,0))],t); s=t>=13.2; p=V((x,y,1.64))
        wx=25-max(0,t-8.2)*2.3*1.05 if t<12 else 25-3.8*2.415-(t-12)*5.0; setze(f,(max(wx,10.2),0,0),pi) if t<13.2 else weg_(f)
        zi=pfad([(0,(9,0,1.4)),(4.6,(13,-1,1.4)),(6.3,(12.15,-2.3,1.30)),(8.3,(12.15,-2.3,1.30)),(9.6,(22,0,1.7)),(16,(22,0,1.8))],t); nah=glatt((t-13.2)/.16); wa=.05 if s else 0
        if s and t<14.6: setze(g,(x+1.22-.42*nah,y,1.64-2.13),pi+.12*math.sin(t*29),.10); zi=p+V((1,0,.04)); gs.location=p+V((0,0,.12)); gs.data.energy=5
        else: weg_(g); gs.data.energy=0
        M=blick(p+V([wa*noise.noise(V((t*14,k_,3))) for k_ in range(3)]),zi,.10*math.sin(t*26)*(1 if s else 0),1 if t<6.2 or 9.4<t<12.6 else .1,t); lampe_(M,0 if t>14.6 else (.55 if s else 1))
if W=='hoehle':
    D=16.0; hoehle(); a=gruppe(mia(True,0)); b=gruppe(mia(True,0,True)); au=MAT['Augapfel'].node_tree.nodes['Principled BSDF']; au.inputs['Emission Color'].default_value=(.9,.9,.8,1); nebel(.022,(.62,.82,.78),(0,0,6),(30,30,18),.4); K=[licht('SPOT',(0,0,19),42000,(.62,.90,.86),.5,(0,0,0),26,.5),licht('AREA',(0,0,10.5),700,(.35,.62,.62),7,(0,0,0)),licht('AREA',(8,0,3),260,(.25,.5,.5),5,(0,0,5))]; E0=[(l,l.data.energy) for l in K]; lampe((-4.9,-1.7,.45),True,45); lampe_=taschenlampe(70,48); exp_=.7
    for y in(1,-1): kasten('Knopf',(.10,.10,.10),'Taste',(-2.7,y,1.15),(0,0,0),.02,2)
    bo=lambda x,y:.22*noise.noise(V(((x/30+.5)*7,(y/30+.5)*7,2)))+math.exp(-(x*x+y*y)/9)
    def bildzeit(t):
        x=pfad([(0,(-8.4,0,0)),(1.5,(-8.3,0,0)),(9,(-3.7,.25,0)),(16,(-3.4,.3,0))],t).x; aus=t>=13.4
        for l,e in E0: l.data.energy=e*(0 if aus and t<14.0 else .06 if aus else 1)
        au.inputs['Emission Strength'].default_value=1.6 if t>=14 else 0; s=(-.02,.48,1.63); (weg_(a),setze(b,s,pi)) if t>=14 else (weg_(b),setze(a,s,pi))
        M=blick((x,.25,1.62+bo(x,.25)),pfad([(0,(0,.5,7)),(2.5,(0,-.5,6)),(5.5,(0,.3,2.6)),(9,(0,.45,2.1)),(16,(0,.48,2.12))],t),0,1 if 1.5<t<9 else .1,t); lampe_(M,0 if aus and t<14 else 1); cd.lens=19+(16*glatt((t-9)/5) if t>9 else 0)
w=bpy.data.worlds.new('w'); S_.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*welt,1)
c=S_.cycles; S_.render.engine='CYCLES'; c=S_.cycles; c.samples=int(os.environ.get('SA','3')); c.use_denoising=True; c.max_bounces=3; c.diffuse_bounces=2; c.volume_bounces=0; c.sample_clamp_indirect=2; c.volume_biased=True; c.volume_max_steps=20; c.denoising_quality='BALANCED'; c.use_light_tree=True; c.use_adaptive_sampling=False; c.caustics_reflective=c.caustics_refractive=False; S_.render.use_persistent_data=True; S_.render.threads_mode='FIXED'; S_.render.threads=int(os.environ.get('TH','4'))
S_.view_settings.view_transform='AgX'; S_.view_settings.look='AgX - Medium High Contrast'; S_.view_settings.exposure=exp_; S_.render.resolution_x,S_.render.resolution_y=B_,H_; S_.render.image_settings.file_format='JPEG'; S_.render.image_settings.quality=95
N_=int(D*FPS); L_=[int(float(q)*FPS) for q in os.environ['NUR'].split(',')] if 'NUR' in os.environ else [i for i in range(N_) if i%TEILE==TEIL]
for i in L_:
    p=f'{ZIEL}/{W}_{i:04}.jpg'
    if os.path.exists(p) and 'NUR' not in os.environ: continue
    t0=time.time(); c.seed=i; bildzeit(i/FPS); bpy.context.view_layer.update(); S_.render.filepath=p; bpy.ops.render.render(write_still=True); print(f'BILD {W} {i} {time.time()-t0:.1f}s',flush=True)

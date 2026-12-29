from flugzeug import *
import flugzeug
from modelle import *
mat('Aussenhaut','Blech',(1.1,1.12,1.15),kachel=1.6,r=.42); mat('Streifen',None,(.32,.05,.03),r=.45); mat('Spant',None,(.16,.18,.13),r=.6,m=.3); mat('Rinde','Rinde',(.8,.8,.8),kachel=.8); mat('Waldboden','Waldboden',kachel=2.2,nor=1.4); mat('Brand','Brand',kachel=2.2,nor=1.4); mat('Ast',None,(.018,.016,.014),r=.9); mat('Nadeln',None,(.016,.026,.018),r=.85)
mat('Fels','Fels',(.9,.9,.9),kachel=2.6,nor=1.6); mat('Klippe','Klippe',kachel=3.2,nor=1.6); mat('Matsch','Matsch',kachel=2,nor=1.3); mat('Bretter','Bretter',(.8,.75,.7),kachel=1.1,nor=1.4); mat('Rost','Rost',kachel=.9,nor=1.2); mat('Beton','Beton',kachel=2.4,nor=1.3); mat('Betonboden','Betonboden',kachel=2.4,nor=1.2,r=.35)
mat('Feuer',None,(1,.13,.008),e=2.2); mat('Kern',None,(1,.30,.03),e=5); mat('Lampenglas',None,(1,.50,.12),e=16); mat('Kaltlicht',None,(.75,.92,1),e=14); mat('Glut',None,(1,.12,.01),e=3); mat('Fensterloch',None,(.004,.004,.005),r=.3)
for i,(f,t) in enumerate((((.16,.07,.035),None),((.05,.075,.05),None),((.10,.03,.028),None),((.035,.05,.085),None),((.24,.19,.12),None))): mat(f'Koffer{i}',None,f,r=.5)
R_=random.Random(13); rr=R_.uniform
def fr(p,o=4): return noise.fractal(V(p),1,2,o)
def gitter(name,nx,ny,punkt,m,k=None):
    """Flaeche aus Rasterpunkten mit fortlaufender UV"""
    b=bmesh.new(); g=[[b.verts.new(punkt(i/nx,j/ny)) for j in range(ny+1)] for i in range(nx+1)]
    [b.faces.new((g[i][j],g[i+1][j],g[i+1][j+1],g[i][j+1])) for i in range(nx) for j in range(ny)]; return neu(name,b,m)
def fels(name,g=1,m='Fels',seed=0,eck=.35,teil=4):
    b=bmesh.new(); bmesh.ops.create_icosphere(b,subdivisions=teil,radius=1); s=V((seed*7.3,seed*3.1,0))
    for v in b.verts: n=v.co.normalized(); c=noise.cell_vector(n*1.6+s); v.co=n*g*(1+eck*noise.noise(n*1.3+s)+eck*.55*(noise.voronoi(n*2.2+s)[0][0]-.4)+.05*fr(n*6+s))
    return neu(name,b,m)
mat('Flamme',None,(1,.30,.03),e=5)
def flammen_shader():
    """Vorschau in Blender: spielt T_Flamme (8x8 Bilder) ab. In UEFN macht das der Flipbook-Knoten."""
    a=MAT['Flamme']; t=a.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new
    def r(op,x,y=None):
        n=N('ShaderNodeMath'); n.operation=op
        for k,q in enumerate((x,y)):
            if q is None: continue
            if isinstance(q,(int,float)): n.inputs[k].default_value=q
            else: L(q,n.inputs[k])
        return n.outputs[0]
    z=N('ShaderNodeValue'); z.name='Zeit'; oi=N('ShaderNodeObjectInfo'); b=r('FLOOR',r('MODULO',r('ADD',z.outputs[0],r('MULTIPLY',oi.outputs['Random'],64)),64)); uv=N('ShaderNodeSeparateXYZ'); L(N('ShaderNodeTexCoord').outputs['UV'],uv.inputs[0])
    sp=r('MODULO',b,8); ze=r('FLOOR',r('DIVIDE',b,8)); kl=lambda q:r('MINIMUM',r('MAXIMUM',q,.01),.99)
    co=N('ShaderNodeCombineXYZ'); L(r('DIVIDE',r('ADD',sp,kl(uv.outputs[0])),8),co.inputs[0]); L(r('DIVIDE',r('ADD',r('SUBTRACT',7,ze),kl(uv.outputs[1])),8),co.inputs[1])
    im=N('ShaderNodeTexImage'); im.image=bpy.data.images.load(TEXD+'/T_Flamme.png',check_existing=True); L(co.outputs[0],im.inputs[0]); e=N('ShaderNodeEmission'); e.inputs[1].default_value=2.3; hs=N('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=1.25; L(im.outputs[0],hs.inputs['Color']); L(hs.outputs[0],e.inputs[0])
    mi=N('ShaderNodeMixShader'); L(im.outputs[1],mi.inputs[0]); L(N('ShaderNodeBsdfTransparent').outputs[0],mi.inputs[1]); L(e.outputs[0],mi.inputs[2]); L(mi.outputs[0],N('ShaderNodeOutputMaterial').inputs[0])
flammen_shader()
def flammen_zeit(bild_): MAT['Flamme'].node_tree.nodes['Zeit'].outputs[0].default_value=bild_
def feuer(ort,h=1,n=7,w=300):
    """Mehrere gekreuzte Flaechen mit der Flammen-Animation, dazu Glut und verkohltes Holz"""
    for i in range(max(3,n//2)):
        g=h*(1.75 if i==0 else rr(.9,1.4)); b=bmesh.new(); u=b.loops.layers.uv.new('UV')
        for k in range(3):
            c,s=math.cos(k*pi/3)*g/2,math.sin(k*pi/3)*g/2; f=b.faces.new([b.verts.new(q) for q in((-c,-s,0),(c,s,0),(c,s,g),(-c,-s,g))])
            for l,q in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): l[u].uv=q
        o=neu('FX_Feuer',b,'Flamme',True,False); a,q=rr(0,2*pi),(0 if i==0 else rr(.15,.45)*h); o.location=(ort[0]+q*math.cos(a),ort[1]+q*math.sin(a),ort[2]-.07*g); o.rotation_euler=(0,0,rr(0,1)); o.visible_shadow=False
    for i in range(9): a=rr(0,2*pi); q=rr(.05,.5)*h; o=kasten('Holz',(rr(.35,.8)*h,.07*h+.02,.07*h+.02),'Ast' if i%3 else 'Glut',(ort[0]+q*math.cos(a),ort[1]+q*math.sin(a),ort[2]+.05*h),(rr(-.3,.3),rr(-.35,.35),rr(0,6)),.01,1)
    licht('POINT',(ort[0],ort[1],ort[2]+h*.7),w,(1,.33,.07),.30*h)
def baum(h=11,seed=0):
    """Verbrannte Fichte: Stamm und haengende, duerre Aeste"""
    r=random.Random(seed); bx,by=r.uniform(-.5,.5),r.uniform(-.5,.5); st=[(bx*(i/10)**2,by*(i/10)**2,h*i/10-.4) for i in range(11)]; t=[rohr('Stamm',st,[.24*(h/11)*(1-i/11.5)+(.10 if i==0 else 0) for i in range(11)],'Rinde',12)]
    for i in range(int(h*8)):
        z=r.uniform(.16,.98)*h; w=r.uniform(0,2*pi); f=1-z/h; l=(.35+2.6*f*r.uniform(.45,1))*(1 if z>h*.32 else .45); c,s=math.cos(w),math.sin(w); x0,y0=bx*(z/h)**2,by*(z/h)**2; p=lambda q,d=0:(x0+c*l*q-s*d,y0+s*l*q+c*d,z-.4-l*.42*q*q+.05*math.sin(q*9+i))
        t.append(rohr('Ast',[p(q) for q in(0,.3,.65,1)],[.030,.02,.012,.003],'Ast',4,False))
        if z>h*.3:
            for q in(.25,.4,.55,.7,.85):
                for d in(-1,1): a=V(p(q)); e=a+V((c*.16-s*d*.30*(1.1-q),s*.16+c*d*.30*(1.1-q),-.16))*l*.55; t.append(rohr('Zweig',[a,(a+e)/2+V((0,0,.03)),e],[.016,.030,.002],'Nadeln',3,False))
    return verbinde('SM_Baum',t)
def boden_hoehe(x,y): return .55*noise.noise(V((x*.13,y*.13,1)))+.16*noise.noise(V((x*.5,y*.5,2)))+.05*fr((x*1.3,y*1.3,3))+max(0,abs(y)-7)*.16+.35*math.exp(-((x-4)**2+(y-1)**2)/60)*-1
def rumpf():
    """Abgerissenes Rumpfstueck, 7 m, Riss vorne (-X)"""
    t=[]; R=1.98; zc=1.0; n=64
    def riss(w): return .55*noise.noise(V((math.cos(w)*2,math.sin(w)*2,5)))+.35*noise.noise(V((math.cos(w)*7,math.sin(w)*7,8)))+.18*((int(w*14)%3)-1)
    for ri,m,inn in((R,'Aussenhaut',0),(R-.10,'Spant',1)):
        def P(u,v,ri=ri): w=2*pi*v; x=-.2+riss(w)+u*(7-riss(w)); k=max(0,.9-u*5)*.16*noise.noise(V((w*4,1,2))); return (x,(ri+k)*math.cos(w),zc+(ri+k)*math.sin(w))
        t.append(gitter('Haut',30,n*2,P,m))
    for i in range(12):                       # Spanten, vorne verbogen herausragend
        x=.1+i*.55; t.append(rohr('Spant',[(x,(R-.13)*math.cos(2*pi*k/40),zc+(R-.13)*math.sin(2*pi*k/40)) for k in range(41)],.035,'Spant',5))
    for i in range(18): w=2*pi*i/18; l=rr(.25,1.1); q=rr(-.35,.25); t.append(rohr('Strebe',[(.5,(R-.12)*math.cos(w),zc+(R-.12)*math.sin(w)),(-.2,(R-.10)*math.cos(w),zc+(R-.10)*math.sin(w)),(-.2-l,(R+q)*math.cos(w+.05),zc+(R+q)*math.sin(w+.05))],[.022,.02,.012],'Spant',5))
    for i in range(16): w=rr(.3,2.8); y,z=(R-.35)*math.cos(w),zc+(R-.35)*math.sin(w); t.append(rohr('Kabel',[(.2,y,z),(-.1,y*.98,z-.2),(-.25+rr(-.2,.2),y*.93,z-rr(.4,1.1))],.008,'PlastikDunkel',4))
    for s in(-1,1):
        for r in range(8):
            x=.75+r*.8; w=.10; y=s*(R+.006)*math.cos(w); z=zc+.18
            t.append(rohr('Rahmen',[(x+a,s*(R+.012-.045*max(0,(b+.16))*1.1),z+b) for a,b in oval(.13,.18,24)+oval(.13,.18,24)[:2]],.014,'Aussenhaut',6)); t.append(kasten('Fenster',(.23,.03,.32),'Fensterloch',(x,s*(R-.018),z),(-s*.09,0,0),.012,2))
        for b0,b1,m in((.52,.66,'Streifen'),): t.append(gitter('Streifen',10,3,lambda u,v,s=s:(.55+u*6.3,s*(R+.008)*math.cos(b0+(b1-b0)*v),zc+(R+.008)*math.sin(b0+(b1-b0)*v)),'Streifen'))
    t.append(kasten('Kabinenboden',(6.4,3.5,.06),'Teppich',(3.7,0,.02),f=0)); return verbinde('SM_Wrack_Rumpf',t)
def wegweiser():
    z=boden_hoehe(-8.6,1.3); t=[rohr('Pfahl',[(-8.6,1.3,z-.3),(-8.6,1.3,z+1.9)],.055,'Rinde',8),kasten('Brett',(.05,1.25,.26),'Bretter',(-8.54,1.3,z+1.55),(.06,0,0),.01,1),schrift('FORSTHAUS',.17,(-8.50,1.3,z+1.55),(pi/2,0,pi/2),'Tuch')]
    verbinde('SM_Wald_Wegweiser',t); lampe((-8.6,.75,z+.02),True,30)
def wrack():
    gitter('SM_Wald_Boden',150,150,lambda u,v:((u-.5)*70,(v-.5)*70,boden_hoehe((u-.5)*70,(v-.5)*70)),'Waldboden')
    gitter('SM_Wald_Brandfleck',60,60,lambda u,v:(3+math.cos(2*pi*u)*v*7*(1+.2*math.sin(u*19)),1+math.sin(2*pi*u)*v*6*(1+.2*math.sin(u*19)),boden_hoehe(3+math.cos(2*pi*u)*v*7*(1+.2*math.sin(u*19)),1+math.sin(2*pi*u)*v*6*(1+.2*math.sin(u*19)))+.035-v**8*.12),'Brand')
    ru=rumpf(); ru.location=(5,2.3,.10); ru.rotation_euler=(.16,-.05,.42)
    # Leitwerk ragt schief aus dem Nebel
    b=bmesh.new(); q=[(0,0),(3.4,0),(4.6,4.9),(3.3,4.9)]; A=[b.verts.new((x,-.12,z)) for x,z in q]; B=[b.verts.new((x,.12,z)) for x,z in q]; b.faces.new(A); b.faces.new(B[::-1]); [b.faces.new((A[k],B[k],B[(k+1)%4],A[(k+1)%4])) for k in range(4)]; bmesh.ops.bevel(b,geom=b.edges[:],offset=.07,segments=2,affect='EDGES'); f=neu('SM_Wrack_Leitwerk',b,'Aussenhaut'); f.location=(13,-6,.1); f.rotation_euler=(.38,-.25,.9)
    k=bank(); k.location=(2.0,-1.1,boden_hoehe(2,-1.1)+.02); k.rotation_euler=(.04,-.10,2.7); kopie(k,(4.2,-3.4,boden_hoehe(4.2,-3.4)+.45),(1.75,.1,.6)); kopie(k,(-.6,3.2,boden_hoehe(-.6,3.2)+.6),(.3,-2.3,1.1))
    for i in range(70):                       # Blechfetzen
        x,y=rr(-5,11),rr(-6,8); g=rr(.12,.75); o=gitter('Fetzen',5,5,lambda u,v:((u-.5)*g*1.6*(1+.4*math.sin(v*9+i)),(v-.5)*g*(1+.3*math.sin(u*8)),.25*g*noise.noise(V((u*2,v*2,i)))),'Aussenhaut' if i%3 else 'Spant'); mod(o,'SOLIDIFY',thickness=.008); anwenden(o); o.location=(x,y,boden_hoehe(x,y)+.07); o.rotation_euler=(rr(-.6,.6),rr(-.6,.6),rr(0,6))
    for i in range(16): x,y=rr(-6,14),rr(-9,9); koffer((x,y,boden_hoehe(x,y)),(rr(-.2,.2)+(pi/2 if i%2 else 0),rr(-.3,.3),rr(0,6)),i)
    for i in range(18): o=fels('Stein',rr(.15,.5),'Klippe',i,teil=3); x,y=rr(-9,14),rr(-9,9); o.location=(x,y,boden_hoehe(x,y))
    bs=[baum(h,i) for i,h in enumerate((11,13,9))]; n=0
    while n<60:
        x,y=rr(-9,30),rr(-20,20)
        if abs(y-.4)<5.5+max(0,x)*.05 and x<17 or abs(y-.4)<3.5 and x<30: continue
        n+=1; kopie(bs[n%3],(x,y,boden_hoehe(x,y)-.1),(rr(-.05,.05),rr(-.05,.05),rr(0,6)),rr(.8,1.25))
    [setattr(b_,'location',(60+i*5,0,0)) for i,b_ in enumerate(bs)]; unterholz([(-7,6.2),(4.5,-7.4),(10,8.4),(17.5,-4.4),(-3,-7.2),(15.5,6.6),(7.5,9.6),(-9.5,-4.6)],boden_hoehe,1)
    for x,y,s,d in((22.2,-3.4,1.3,.3),(21.6,4.6,1.5,2.0),(23.4,5.2,1.7,4.0),(23.2,-4.6,1.8,1.0)): ph('namaqualand_boulder_04',(x,y,boden_hoehe(x,y)-.35),d,s)
    # Stolleneingang bei x = 23
    t=[]
    for i in range(64):
        w_=rr(-.35,pi+.35); g_=rr(.9,1.7); r=1.55+1.25*abs(math.sin(w_))+g_*1.25+rr(0,1.5); o=fels('Stein',g_,'Fels',200+i,teil=3); o.location=(24.9+rr(-.5,2.4),.4+r*math.cos(w_),r*math.sin(w_)+boden_hoehe(24,.4)); t.append(o)
    z=boden_hoehe(23,.4)
    for s in(-1,1): t.append(kasten('Stempel',(.26,.26,2.7),'Bretter',(23.0,.4+s*1.25,z+1.2),(s*.05,0,0),.02,2))
    t+=[kasten('Kappe',(.28,3.2,.28),'Bretter',(23.0,.4,z+2.55),(.03,0,0),.02,2),kasten('Schild',(.05,1.0,.42),'Bretter',(22.84,.4,z+2.55),(-.06,0,0),.01,1),schrift('13',.34,(22.80,.4,z+2.55),(pi/2,0,-pi/2),'Streifen'),kasten('Dunkel',(.1,8,5),'Ast',(27.6,.4,z+1.6),f=0)]
    verbinde('SM_Wald_Eingang',t); licht('POINT',(24.6,1.5,z+.5),16,(1,.40,.12),.15)
    for p,h,w in(((3.6,.9),1.1,120),((7.6,-1.2),.8,60),((10.8,6.4),1.9,260),((.6,4.6),.55,26),((12.6,-4.6),1.1,90)): feuer((*p,boden_hoehe(*p)),h,9,w)
    wegweiser()
def unterholz(P,h,seed=0):
    """Stuempfe, Staemme, Aeste, Farne und Moosfelsen von Poly Haven rund um feste Punkte"""
    r=random.Random(seed); st=[ph_teil('rock_moss_set_01',a,b,'PH_Moosfels') for a,b in(((-9,-1.4),(-9,0)),((-1.4,1.4),(0,9)))]
    for i,(x,y) in enumerate(P):
        u=lambda k=1.4:(x+r.uniform(-k,k),y+r.uniform(-k,k))
        a=u(.3); ph(('tree_stump_01','dead_tree_trunk')[i%2],(*a,h(*a)-.05),r.uniform(0,6),r.uniform(.8,1.2) if i%2==0 else 1.5)
        for _ in range(2): a=u(); ph('dry_branches_medium_01',(*a,h(*a)-.02),r.uniform(0,6),r.uniform(1,1.6))
        for _ in range(2): a=u(); ph('fern_02',(*a,h(*a)-.03),r.uniform(0,6),r.uniform(.7,1.1))
        a=u(1.8); kopie(st[i%2],(*a,h(*a)-.15),(0,0,r.uniform(0,6)),r.uniform(.45,.8))
KO={}
def koffer(ort,dreh=(0,0,0),i=0,s=None):
    v=i%5
    if v not in KO:
        g=((.70,.24,.46),(.58,.20,.40),(.80,.28,.52),(.50,.18,.36),(.64,.22,.44))[v]; t=[kasten('K',g,f'Koffer{v}',(0,0,g[2]/2),(0,0,0),.035,3)]
        for x in(-.32,.32): t.append(kasten('Band',(.045,g[1]+.012,g[2]+.012),'Spant' if v%2 else 'Koffer0',(x*g[0]*1.0,0,g[2]/2),(0,0,0),.02,2))
        t.append(kasten('Naht',(g[0]+.008,.010,g[2]+.008),'PlastikDunkel',(0,0,g[2]/2),(0,0,0),.03,2)); t.append(rohr('Griff',[(-.07,0,g[2]),(-.06,0,g[2]+.045),(.06,0,g[2]+.045),(.07,0,g[2])],.012,'PlastikDunkel',6))
        if v in(1,3):                         # echte Fotokoffer von Poly Haven dazwischen
            [bpy.data.objects.remove(q) for q in t]; KO[v]=ph_teil('vintage_suitcase',(-9,0) if v==1 else (0,9),name=f'SM_Koffer_{v}',tris=420); return koffer(ort,dreh,i,s)
        for x in(-.2,.2): t.append(kasten('Schloss',(.05,.012,.035),'Chrom',(x*g[0]*2*.6,-g[1]/2-.004,g[2]*.93),(0,0,0),.004,1))
        t.append(kasten('Anhaenger',(.05,.004,.09),'Papier',(.09,-g[1]/2-.012,g[2]-.05),(.1,.2,0),.002,1)); KO[v]=verbinde(f'SM_Koffer_{v}',t); KO[v].location=(0,0,-50)
    return kopie(KO[v],ort,dreh,s or rr(.9,1.12))
def stollen(l=22,windung=1):
    """Bergwerksstollen entlang +X mit Holzbau"""
    m=lambda x:1.1*windung*math.sin(x*.17)
    def P(u,v):
        x=u*l; w=2*pi*v; a,b=1.75,1.55; c,s=math.cos(w),math.sin(w); q=V((x*.55,c*1.4,s*1.4)); d=1+.30*noise.noise(q)+.24*(noise.voronoi(q*1.7)[0][0]-.35)+.07*fr((x*2.5,c*4,s*4)); y,z=a*d*c,1.25+b*d*s; return (x,m(x)+y,max(z,.02+.10*noise.noise(V((x*1.2,y*1.6,4)))+.05*fr((x*3,y*3,1))) if s<0 else z)
    gitter('SM_Stollen_Fels',int(l*9),110,P,'Fels'); t=[]
    for i in range(int(l/2.4)):
        x=1.2+i*2.4; y=m(x); k=rr(-.05,.05)
        for s in(-1,1): t.append(kasten('Stempel',(.20,.20,2.35),'Bretter',(x,y+s*1.18,1.12),(s*.07,k,0),.02,2))
        t.append(kasten('Kappe',(.22,2.75,.22),'Bretter',(x,y,2.30),(rr(-.04,.04),0,k),.02,2))
        for j in range(3): t.append(kasten('Verzug',(2.5,rr(.14,.22),.035),'Bretter',(x+1.2,y+(j-1)*.6+rr(-.1,.1),2.44+rr(-.03,.03)),(rr(-.1,.1),rr(-.03,.03),rr(-.05,.05)),.006,1))
    for i in range(int(l/.62)): x=.3+i*.62; t.append(kasten('Bohle',(rr(.20,.30),1.7,.05),'Bretter',(x,m(x)+rr(-.12,.12),.13+rr(-.02,.03)),(rr(-.05,.05),rr(-.04,.04),rr(-.25,.25)),.008,1))
    for i in range(14): o=fels('Stein',rr(.12,.42),'Fels',i,teil=3); x=rr(.5,l-1); o.location=(x,m(x)+(1.25+rr(0,.3))*R_.choice((-1,1)),.12); t.append(o)
    verbinde('SM_Stollen_Holz',t)
    for i,x,s,d,k in(('picke_dirty_01',4.4,1.2,.4,(-.28,0)),('rusted_spade_01',11.3,-1.2,2.8,(.25,0)),('wooden_crate_01',13.2,1.15,.3,(0,0)),('barrel_03',17.2,1.1,0,(0,0)),('old_gas_mask',10.2,1.1,.4,(1.45,0)),('street_rat',6.1,-.9,1.0,(0,0))): ph(i,(x,m(x)+s,.14),d,1.5 if i=='street_rat' else 1,k)
    return m
def lampe(ort,an=True,w=45):
    o=ph('Lantern_01',ort,(ort[0]*7+ort[1]*3)%6,1.35); o.name='PH_Lantern_01'
    if an: rohr('SM_Lampenlicht',[(ort[0],ort[1],ort[2]+z) for z in(.135,.16,.20,.225)],[.012,.030,.026,.008],'Lampenglas',10)
    if an: licht('POINT',(ort[0],ort[1],ort[2]+.13),w,(1,.42,.10),.05).data.use_shadow=False
    return o
def regal(l=4.8,h=3.4,fuell=1,seed=0):
    r=random.Random(seed); t=[]
    for x in(0,l/3,2*l/3,l):
        for y in(0,.75): t.append(kasten('Pfosten',(.06,.06,h),'Rost',(x,y,h/2),(0,0,0),.006,1))
    for k in range(4): t.append(kasten('Boden',(l+.06,.80,.05),'Rost',(l/2,.375,.12+k*(h-.2)/3.6),(0,0,0),.006,1))
    return verbinde('SM_Halle_Regal',t)
def kofferhalle():
    """Halle mit dem Gepaeck aller verschwundenen Fluege, 26 x 15 m"""
    L,B,Hh=26,15,5.2; t=[kasten('Boden',(L,B,.2),'Betonboden',(L/2,0,-.1),f=0),kasten('Decke',(L,B,.3),'Beton',(L/2,0,Hh+.15),f=0)]
    for s in(-1,1): t.append(kasten('Wand',(L,.4,Hh),'Beton',(L/2,s*(B/2+.2),Hh/2),f=0))
    for x in(-.2,L+.2):
        for y,b in((-4.45,6.1),(4.45,6.1)): t.append(kasten('Stirn',(.4,b,Hh),'Beton',(x,y,Hh/2),f=0))
        t.append(kasten('Sturz',(.4,2.9,Hh-2.7),'Beton',(x,0,2.7+(Hh-2.7)/2),f=0)); t.append(kasten('Zarge',(.5,.14,2.7),'Rost',(x,1.42,1.35),f=.01)); t.append(kasten('Zarge',(.5,.14,2.7),'Rost',(x,-1.42,1.35),f=.01))
    for i in range(6): t.append(kasten('Balken',(.45,B,.55),'Beton',(2+i*4.4,0,Hh-.27),f=.02))
    verbinde('SM_Halle_Bau',t); r=regal(); r.location=(0,0,-50)
    for zi,y in enumerate((-6.6,-3.0,2.25,5.85)):
        for i in range(4):
            x=2+i*5.7; kopie(r,(x,y,0))
            for k in range(4):
                z=.145+k*3.2/3.6; q=x+.35
                while q<x+4.6:
                    if rr(0,1)<.84: koffer((q,y+.38+rr(-.08,.08),z),(0,rr(-.05,.05),rr(-.18,.18)+(pi if rr(0,1)<.5 else 0)),int(rr(0,5)),rr(.85,1.12) if k<3 else rr(.7,.9))
                    q+=rr(.72,.95)
    for i in range(26): koffer((rr(3,23),(1 if i%2 else -1)*(rr(1.15,1.75) if i%3 else rr(5.0,5.4)),.0),(R_.choice((0,-pi/2)),0,rr(0,6)),i)
    for i in range(30): x,y=rr(1,25),rr(-2,2); kasten('Papier',(.21,.297,.002),'Papier',(x,y,.004+i*.0001),(0,0,rr(0,6)),0)
    for i,x,y,z,d in(('hand_truck',.5,-2.6,0,1.6),('cardboard_box_01',.35,3.0,0,.1),('cardboard_box_01',.35,2.45,0,1.6),('security_camera_01',25.6,3.2,3.4,-pi/2),('street_rat',8.0,.9,0,2)): ph(i,(x,y,z),d,1.5 if i=='street_rat' else 1)
    for i in range(5):
        x=3.5+i*4.7; kasten('SM_Halle_Leuchte',(1.5,.26,.09),'Rost',(x,0,Hh-1.05),(0,0,0),.02,2); kasten('Roehre',(1.35,.05,.03),'Kaltlicht' if i in(1,3) else 'Tuch',(x,0,Hh-1.11),(0,0,0),.01,2)
        for s in(-.6,.6): rohr('Kette',[(x+s,0,Hh-1.0),(x+s,0,Hh)],.008,'Rost',4)
        if i in(1,3): licht('AREA',(x,0,Hh-1.16),75 if i==1 else 60,(.66,.88,.95),.9,(x,0,0))
def hoehle():
    """Grosse Hoehle, Radius 13 m, Loch in der Decke, Sitze haengen an Gurten"""
    def P(u,v):
        w=2*pi*u; e=(-.10+1.02*v)*pi/2; c,s=math.cos(e),math.sin(e); n=V((math.cos(w)*c,math.sin(w)*c,s)); d=1+.26*noise.noise(n*2.1)+.20*(noise.voronoi(n*4.5)[0][0]-.3)+.05*fr(n*11,4); x,y,z=n.x*13*d,n.y*13*d,s*12*d
        if v>.86: k=(v-.86)/.14; r=max(.02,1.9*(1+.25*math.sin(w*5))); x=x*(1-k)+math.cos(w)*r*k; y=y*(1-k)+math.sin(w)*r*k; z=z+k*6
        return (x,y,z)
    gitter('SM_Hoehle_Fels',240,110,P,'Klippe')
    gitter('SM_Hoehle_Boden',90,90,lambda u,v:((u-.5)*30,(v-.5)*30,.22*noise.noise(V((u*7,v*7,2)))+.10*fr((u*22,v*22,1))+1.0*math.exp(-(((u-.5)*30)**2+((v-.5)*30)**2)/9)+max(0,math.hypot((u-.5)*30,(v-.5)*30)-9)*.25),'Matsch')
    for i in range(46):
        w=rr(0,2*pi); r=rr(7.5,12); o=fels('Block',rr(.4,1.7),'Klippe',i,teil=4); o.location=(r*math.cos(w),r*math.sin(w),rr(0,.5)); o.scale=(1,1,rr(.7,1.5))
        if r<9 and abs((w-pi+pi)%(2*pi)-pi)<.35: o.location.x*=1.4
    # Reihe 13: der einzelne Sitz auf dem Steinhaufen
    for i in range(16): w=rr(0,2*pi); o=fels('Sockel',rr(.3,.65),'Fels',90+i,teil=3); o.location=(1.35*math.cos(w),1.35*math.sin(w),.75)
    b=bank(); b.location=(0,0,1.12); b.rotation_euler=(0,.03,pi)
    for i in range(34):                      # haengende Sitze und Gurte
        w=rr(0,2*pi); r=rr(3.6,10.5); x,y=r*math.cos(w),r*math.sin(w); z=rr(3.6,8.2)
        if x<-2 and abs(y)<2.4 and z<5: z+=2.5
        kopie(b,(x,y,z),(rr(-.35,.35),rr(-.35,.35),rr(0,6)),rr(.8,1.0))
        for s in(-.4,.4): rohr('Gurt',[(x+s,y,z+1),(x+s*.8+.1*math.sin(i),y,(z+13)/2),(x+s*.6,y,13)],.016,'Lumpen',4,False)
    for i in range(24): w=rr(0,2*pi); r=rr(2.4,7); koffer((r*math.cos(w),r*math.sin(w),.22+max(0,1-(r/3)**2)*.6),(R_.choice((0,-pi/2)),rr(-.2,.2),rr(0,6)),i)
if __name__=='__main__':
    w=sys.argv[1]; SA=int(os.environ.get('SA','56'))
    if w=='wrack':
        wrack(); licht('SUN',(0,0,20),.55,(.50,.68,1),.08,(9,6,0)); nebel(.022,(.55,.68,.82),(8,0,8),(90,80,22),.3); licht('SPOT',(-6.2,-1.9,1.75),420,(.85,.93,1),.04,(2,-.3,.5),40); bild('04_wald_wrack',(-5.2,-2.2,1.70),(4.0,.9,1.45),20,SA,(.022,.034,.050),exp=.9)
    if w=='eingang':
        wrack(); licht('SUN',(0,0,20),.55,(.50,.68,1),.08,(9,6,0)); nebel(.022,(.55,.68,.82),(8,0,8),(90,80,22),.3); f=mia(False,0); versetze(f,(21.5,.4,boden_hoehe(21.5,.4)+.56),(0,0,pi)); licht('SPOT',(14.8,-.6,1.5),300,(.85,.93,1),.04,(22,.4,1.0),30); bild('09_stolleneingang',(14.6,-.3,1.65),(23,.45,1.55),24,SA,(.022,.034,.050),exp=1.0)
    if w=='stollen':
        m=stollen(); f=wesen('steht'); versetze(f,(10.2,m(10.2)-.1,.12),(0,.10,pi),.84); lampe((2.7,m(2.7)-.75,.17),True,22); nebel(.020,(.70,.78,.70),(11,0,1.5),(24,9,6),.3); licht('SPOT',(.75,m(.7)-.25,1.45),420,(.85,.95,.92),.03,(9,m(9)-.1,1.2),44); licht('AREA',(14,m(14),2.1),45,(.35,.65,.60),.6,(10,m(10),1.2)); bild('05_stollen',(.8,m(.8)+.05,1.60),(9,m(9)+.05,1.25),19,SA,exp=.7)
    if w=='halle':
        kofferhalle(); f=mia(False,0); versetze(f,(17.5,.25,.56),(0,0,0)); nebel(.030,(.70,.85,.85),(13,0,2.6),(27,15.5,5.6),.3); licht('SPOT',(.6,-.3,1.6),80,(.9,.96,1),.03,(9,0,.9),34); bild('06_kofferhalle',(.7,-.25,1.62),(13,.15,1.45),20,SA,exp=1.0)
    if w=='hoehle':
        hoehle(); f=mia(True,0); versetze(f,(-.02,.48,1.63),(0,0,0)); versetze([hase()],(-1.9,-1.0,.98),(0,0,2.8)); nebel(.022,(.62,.82,.78),(0,0,6),(30,30,18),.4); licht('SPOT',(0,0,19),42000,(.62,.90,.86),.5,(0,0,0),26,.5); licht('AREA',(0,0,10.5),700,(.35,.62,.62),7,(0,0,0)); licht('AREA',(8,0,3),260,(.25,.5,.5),5,(0,0,5)); licht('SPOT',(-7.4,-.6,1.7),160,(1,.80,.60),.05,(0,0,1.7),50); lampe((-4.9,-1.7,.45),True,45); bild('07_hoehle',(-7.2,.5,1.70),(0,.1,3.0),18,SA,exp=.9)
    if w=='schreck':
        m=stollen(8); f=wesen('greift'); versetze(f,(3.12,m(3.2)+.02,-.38),(.10,.10,pi+.42)); licht('SPOT',(1.65,m(1.7)-.25,1.45),26,(.86,.95,1),.02,(3,m(3)-.02,1.85),62); licht('AREA',(5.2,m(5)+.6,2.2),18,(.3,.6,.6),.5,(3.2,m(3),1.6)); nebel(.04,(.7,.8,.8),(4,0,1.5),(9,9,6),.3); bild('08_schreckmoment',(1.75,m(1.8)+.02,1.58),(3.1,m(3.1)+.02,1.86),21,SA,rollen=-.12,exp=.6)
    print('Dreiecke',dreiecke())

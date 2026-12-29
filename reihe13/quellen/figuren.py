from bau import *
mat('Regenjacke',None,(.80,.42,.02),r=.32); mat('Haar',None,(.045,.022,.012),r=.42); mat('Kinderhaut',None,(.55,.36,.28),r=.48); mat('Jeans','Sitz',(.55,.6,.7),kachel=.25,r=.9); mat('Stiefel',None,(.42,.02,.02),r=.25); mat('Plueschfell','Fleece',(3.6,3.3,2.9),kachel=.16,nor=1.6,r=.95); mat('Knopf',None,(.01,.01,.012),r=.15); mat('Augapfel',None,(.60,.58,.54),r=.12); mat('Pupille',None,(.012,.008,.006),r=.05); mat('Naht',None,(.10,.03,.03),r=.8)
def hase(ort=(0,0,0),dreh=(0,0,0),s=1):
    """Stoffhase Herr Loeffel, sitzend, etwa 34 cm, Blick nach +X"""
    t=[masse('Hase',[(0,0,.09,.062,.068,.085),(.012,0,.215,.062,.068,.06),(.055,0,.198,.03,.036,.026),((-.005,.032,.25),(-.02,.055,.40),.02,.026),((-.02,.055,.40),(-.03,.06,.45),.026,.012),((-.005,-.032,.25),(.0,-.085,.33),.02,.026),((.0,-.085,.33),(.02,-.135,.27),.026,.014),
        ((.0,.06,.14),(.05,.085,.065),.023,.02),((.0,-.06,.14),(.05,-.085,.065),.023,.02),((.03,.04,.035),(.13,.06,.03),.033,.03),((.03,-.04,.035),(.13,-.06,.03),.033,.03)],'Plueschfell',.0055,5,((.003,.03),))]
    k=bmesh.new(); bmesh.ops.create_uvsphere(k,u_segments=16,v_segments=10,radius=.013,matrix=Matrix.Translation((.066,.026,.232))@Matrix.Diagonal((.6,1,1,1))); t.append(neu('Auge',k,'Knopf'))
    for a in(-1,1): t.append(rohr('X',[(.069,-.026-.011,.232-.011*a),(.073,-.026,.232),(.069,-.026+.011,.232+.011*a)],.0022,'Naht',6))
    t.append(rohr('Mund',[(.084,.022,.189),(.088,.010,.184),(.089,0,.19),(.088,-.010,.184),(.084,-.022,.189)],.0018,'Naht',6))
    for i in range(6): z=.04+i*.022; t.append(rohr('Naht',[(.061,-.008,z),(.066,0,z+.003),(.061,.008,z)],.0016,'Naht',5))
    o=verbinde('Hase',t); o.location=ort; o.rotation_euler=dreh; o.scale=(s,)*3; return o
def mia(sitz=True,blick=0,offen=False):
    """Mia (8), gelbe Regenjacke mit Kapuze, Haare vor dem Gesicht. Sitzflaeche = Ursprung, Blick nach +X. blick = Kopfdrehung"""
    t=[]; j=[(0,0,.12,.118,.135,.14),(0,0,.26,.100,.130,.13),(-.005,0,.355,.075,.150,.055),(.01,0,.02,.150,.165,.065)]
    for a in(-1,1): j+=[((-.005,a*.150,.350),(.045,a*.205,.175),.052,.045),((.045,a*.205,.175),(.195,a*.080,.135),.045,.040)]
    ko=masse('Jacke',j,'Regenjacke',.007,5)
    for v in ko.data.vertices:            # Falten: am Bauch waagrecht, an den Aermeln quer zum Arm
        c=v.co; arm=min(1,max(0,(abs(c.y)-.11)/.04)); f=math.sin(c.z*95+4*noise.noise(c*9))*(1-arm)*.0022*(1 if c.z<.30 else .3)+math.sin((c.z-c.x)*105+3*noise.noise(c*8))*arm*.0028+.005*noise.noise(c*7); v.co=c+v.normal*f
    t.append(ko); t+=[rohr('Reiss',[(.121-.0,0,.02),(.122,0,.10),(.108,0,.20),(.094,0,.29),(.070,0,.38)],.0045,'Naht',6)]
    for z,x in((.06,.124),(.15,.117),(.24,.103),(.32,.086)): t.append(kasten('Druckknopf',(.007,.018,.018),'Knopf',(x,.018,z),(0,0,0),.003,2))
    for a in(-1,1): t.append(kasten('Tasche',(.010,.085,.012),'Regenjacke',(.112,a*.072,.115),(0,-.15,a*.55),.004,2))
    if sitz:
        for a in(-1,1):
            t.append(masse('Bein',[((.0,a*.075,.015),(.33,a*.08,.03),.068,.052),((.33,a*.08,.03),(.36,a*.08,-.20),.05,.043)],'Jeans',.009,4,((.008,.07),(.004,.025)))); t.append(masse('Stiefel',[((.36,a*.08,-.17),(.365,a*.08,-.33),.053,.05),((.37,a*.08,-.345),(.46,a*.08,-.35),.044,.04)],'Stiefel',.008,4))
    else:
        for a in(-1,1): t.append(masse('Bein',[((0,a*.065,.0),(.01,a*.07,-.42),.06,.045)],'Jeans',.009,4,((.008,.07),))); t.append(masse('Stiefel',[((.01,a*.07,-.30),(.01,a*.07,-.50),.055,.05),((.02,a*.07,-.52),(.10,a*.075,-.525),.045,.042)],'Stiefel',.008,4))
    for a in(-1,1):
        h=[((.20,a*.075,.135),(.235,a*.06,.13),.024,.026)]+[((.24,a*(.06-.012*i),.135-.008*i),(.275,a*(.04-.008*i),.12-.012*i),.009,.008) for i in range(4)]; t.append(masse('Hand',h,'Kinderhaut',.004,4))
        t.append(rohr('Buendchen',[(.185,a*.083,.137),(.203,a*.073,.134)],.043,'Regenjacke',14))
    # Kopf und Kapuze (eigene Gruppe, drehbar)
    k=[masse('Kopf',[(0,0,.555,.084,.072,.092),(.030,0,.510,.050,.050,.052),(.060,.030,.525,.022,.024,.024),(.060,-.030,.525,.022,.024,.024),(.058,0,.478,.020,.022,.018),((.074,0,.558),(.089,0,.533),.008,.0115),(.069,0,.503,.017,.023,.009),((-.01,0,.42),(0,0,.50),.036,.042)],'Kinderhaut',.0045,3)]
    for a in(-1,1):
        for r_,x,m in((.0135,.0655,'Augapfel'),(.0085,.0712,'Pupille')): b=bmesh.new(); bmesh.ops.create_uvsphere(b,u_segments=18,v_segments=12,radius=r_,matrix=Matrix.Translation((x,a*.029,.556))); k.append(neu('Auge',b,m))
        k.append(rohr('Lid',[(.066,a*.013,.560),(.0765,a*.022,.5685),(.0775,a*.031,.5695),(.069,a*.044,.561)],.0042,'Kinderhaut',8)); k.append(rohr('Braue',[(.080,a*.014,.583),(.080,a*.028,.587),(.069,a*.045,.580)],.003,'Haar',6))
    k.append(rohr('Mundspalt',[(.0755,.022,.5035),(.0845,.010,.5022),(.0862,0,.5026),(.0845,-.010,.5022),(.0755,-.022,.5035)],.0016,'Naht',6))
    ka=masse('Kapuze',[(-.028,0,.565,.108,.104,.118),(-.095,0,.605,.045,.045,.045),((-.045,-.03,.44),(-.045,.03,.44),.085,.085),((-.03,-.05,.405),(-.03,.05,.405),.065,.065)],'Regenjacke',.006,5)
    for v in ka.data.vertices: c=v.co; v.co=c+v.normal*(.0025*math.sin(math.atan2(c.y,c.z-.5)*3+c.x*70)*max(0,min(1,-c.x*12))+.004*noise.noise(c*9))
    b=bmesh.new(); b.from_mesh(ka.data); ry,rz,mz=.080,.105,.553
    bmesh.ops.delete(b,geom=[v for v in b.verts if v.co.x>-.004 and (abs(v.co.y)/ry)**2+(abs(v.co.z-mz)/rz)**2<1],context='VERTS'); b.to_mesh(ka.data); b.free(); mod(ka,'SOLIDIFY',thickness=.006,offset=-1); anwenden(ka); wuerfeluv(ka,1); k.append(ka)
    # Saum der Kapuze auf der Oeffnung
    from mathutils.bvhtree import BVHTree
    bv=BVHTree.FromPolygons([v.co for v in ka.data.vertices],[p.vertices for p in ka.data.polygons]); sa=[]
    for i in range(44): w=2*pi*i/44; q=bv.find_nearest(V((.055,ry*1.03*math.cos(w),mz+rz*1.03*math.sin(w))))[0]; sa.append(q+V((.004,0,0)))
    sa=[(sa[i-1]+sa[i]*2+sa[(i+1)%44])/4 for i in range(44)]; k.append(rohr('Saum',sa+sa[:2],.0085,'Regenjacke',10))
    r=random.Random(3)
    for i in range(190):                  # lange nasse Straehnen, vorne gescheitelt: ein Auge bleibt frei
        w=r.uniform(-1.55,1.55); vorn=abs(w)<.62
        if offen and abs(w)<.80 and (r.random()<.93): continue
        if vorn and -.62<w<.10 and r.random()<.86: continue
        y0=.076*math.sin(w); x0=.004+.083*math.cos(w); z0=.632-.03*abs(math.sin(w)); l=r.uniform(.20,.33); p=[(-.02,y0*.55-.006,z0+.018),(x0-.022,y0*.85,z0+.006)]
        for s_ in range(1,7): f=s_/6; p.append((x0+.006*math.sin(f*3+i)*f+.010*f-.035*f*f*abs(math.sin(w)),y0*(1+.06*f)+.006*math.sin(f*5+i*1.7)*f,z0-l*f))
        k.append(rohr('Haar',p,[.003,.0042,.0045,.0045,.004,.0035,.0028,.0008],'Haar',4,False))
    kopf=verbinde('Mia_Kopf',k); kopf.matrix_world=Matrix.Translation((0,0,.45))@Matrix.Rotation(blick,4,'Z')@Matrix.Rotation(.16,4,'Y')@Matrix.Translation((0,0,-.45))
    return [verbinde('Mia_Koerper',t),kopf]
def versetze(teile,ort,dreh=(0,0,0),s=1):
    M=Matrix.Translation(ort)@Matrix.Rotation(dreh[2],4,'Z')@Matrix.Rotation(dreh[1],4,'Y')@Matrix.Rotation(dreh[0],4,'X')@Matrix.Scale(s,4)
    bpy.context.view_layer.update()
    for o in teile: o.matrix_world=M@o.matrix_world

# ------------------------------------------------------------------ Das Wesen: "Der Dreizehnte"
mat('Wesen','Rinde',(1.5,1.55,1.35),kachel=.42,nor=.8,r=.5); mat('Maul',None,(.05,.004,.004),r=.12); mat('Zahn',None,(.50,.43,.28),r=.3); mat('Glutauge',None,(.95,.97,1),e=7); mat('Lumpen','Sitz',(.10,.10,.12),kachel=.4,nor=1.5,r=.95)
def wesen(pose='steht'):
    """Fertige Figur aus dem Zwischenspeicher, sonst neu bauen"""
    d=os.environ.get('CACHE','/tmp')+f'/wesen_{pose}.blend'
    if os.path.exists(d):
        with bpy.data.libraries.load(d) as (a,b): b.objects=a.objects
        for o in b.objects:
            bpy.context.scene.collection.objects.link(o)
            for i,m in enumerate(o.data.materials): o.data.materials[i]=MAT[m.name.split('.')[0][3:]]
        return list(b.objects)
    t=wesen_bauen(pose); bpy.data.libraries.write(d,set(t)); return t
def wesen_bauen(pose):
    """Duerr, 2,6 m gross, zu lange Arme, aufgerissenes Maul, Reste eines Sicherheitsgurts. Fuesse = Ursprung, Blick +X"""
    A={'steht':[((0,.23,2.02),(.02,.40,1.50),(.10,.36,.92)),((0,-.23,2.02),(.02,-.40,1.50),(.10,-.36,.92))],
       'greift':[((.02,.23,2.02),(.38,.52,1.80),(.92,.36,2.02)),((.02,-.23,2.02),(.36,-.50,1.62),(.95,-.28,1.66))]}[pose]
    j=[(0,0,1.86,.145,.205,.20),(.02,0,1.64,.125,.165,.17),(-.01,0,1.38,.085,.115,.18),(0,0,1.16,.10,.145,.10),((-.02,0,2.02),(.06,0,2.17),.062,.052)]
    for i in range(6):                        # Rippen
        z=1.96-i*.068
        for a in(-1,1): j+=[((-.09,a*.07,z+.03),(.03,a*(.205-.012*i),z),.017,.018),((.03,a*(.205-.012*i),z),(.145-.006*i,a*.055,z-.03),.018,.014)]
    j+=[((-.155,0,1.98-i*.095),(-.160,0,1.965-i*.095),.024,.02) for i in range(9)]
    for a in(-1,1): j+=[((.05,a*.04,2.02),(.02,a*.24,2.045),.018,.026),((0,a*.09,1.12),(.10,a*.13,.62),.082,.05),(.11,a*.13,.60,.055,.05,.06),((.10,a*.13,.60),(-.02,a*.13,.10),.052,.030),((-.04,a*.13,.05),(.20,a*.15,.025),.038,.026)]+[((.18,a*.13+k*.022,.03),(.28,a*.13+k*.032,.015),.015,.010) for k in(-1,0,1)]
    for s_,e_,h_ in A:
        s_,e_,h_=V(s_),V(e_),V(h_); j+=[(s_,e_,.050,.034),(e_.x,e_.y,e_.z,.043,.043,.043),(e_,h_,.038,.024)]; d=(h_-e_).normalized(); q=d.cross(V((0,0,1)) if abs(d.z)<.8 else V((1,0,0))).normalized(); n=q.cross(d)
        j.append((h_,h_+d*.10,.036,.042))
        for k in range(5):
            o=(k-2)*.024; l=(.17,.24,.27,.24,.18)[k]; p0=h_+d*.09+q*o; p1=p0+d*l*.5+q*o*1.0+n*.035; p2=p1+d*l*.5+q*o*.2-n*.05; j+=[(p0,p1,.0145,.0125),(p1,p2,.013,.006)]
    t=[masse('Wesen',j,'Wesen',.011,3,((.006,.05),))]
    # Kopf: Schaedel mit tiefen Augenhoehlen und viel zu grossem Maul
    k=masse('Schaedel',[(.075,0,2.29,.120,.098,.125),(.045,0,2.34,.125,.105,.105),((.13,.052,2.245),(.10,.085,2.27),.026,.024),((.13,-.052,2.245),(.10,-.085,2.27),.026,.024),((.165,.05,2.325),(.178,0,2.312),.018,.016),((.165,-.05,2.325),(.178,0,2.312),.018,.016),((.05,.082,2.24),(.115,.060,2.02),.026,.024),((.05,-.082,2.24),(.115,-.060,2.02),.026,.024),((.115,.060,2.02),(.150,0,2.005),.026,.026),((.115,-.060,2.02),(.150,0,2.005),.026,.026),((.13,.045,2.20),(.165,0,2.205),.022,.022),((.13,-.045,2.20),(.165,0,2.205),.022,.022)],'Wesen',.006,2,((.004,.035),))
    for v in k.data.vertices:                 # Augenhoehlen und Nasenloch eindruecken
        for y in(-.043,.043,0):
            z,r_,s_=(2.283,.034,.060) if y else (2.243,.017,.028); d=math.hypot(v.co.y-y,(v.co.z-z)); 
            if v.co.x>.08 and d<r_: v.co.x-=s_*(1-(d/r_)**2)
    k.data.update(); t.append(k)
    b=bmesh.new(); bmesh.ops.create_uvsphere(b,u_segments=20,v_segments=14,radius=1,matrix=Matrix.Translation((.075,0,2.11))@Matrix.Diagonal((.060,.062,.092,1))); t.append(neu('Rachen',b,'Maul'))
    r=random.Random(5)
    for unten in(0,1):
        for i in range(11):
            w=(i-5)/5*1.15; y=.060*math.sin(w); x=.095+.068*math.cos(w); z=2.030 if unten else 2.188; l=r.uniform(.030,.062)*(1 if unten else -1); t.append(rohr('Zahn',[(x,y,z),(x+.004,y*.98,z+l*.6),(x-.006,y*.9,z+l)],[.0085,.006,.0008],'Zahn',6))
    for a in(-1,1): b=bmesh.new(); bmesh.ops.create_uvsphere(b,u_segments=14,v_segments=10,radius=.0105,matrix=Matrix.Translation((.150,a*.043,2.283))); t.append(neu('Auge',b,'Glutauge'))
    for i in range(46):                       # duenne nasse Haare
        w=r.uniform(.9,2*pi-.9); x0,y0=.04+.10*math.cos(w),.085*math.sin(w); l=r.uniform(.25,.62); t.append(rohr('Haar',[(x0*.4+.02,y0*.4,2.43),(x0,y0,2.36)]+[(x0-.02*f+.02*math.sin(i+f*4),y0*(1+.35*f)+.015*math.sin(i*2+f*5),2.36-l*f) for f in(.25,.5,.75,1)],[.003,.004,.004,.0035,.0025,.0006],'Haar',4,False))
    # Lumpen und Sicherheitsgurt
    for i in range(15): w=2*pi*i/15; l=r.uniform(.25,.60); c,s_=math.cos(w),math.sin(w); q=rohr('Fetzen',[(.105*c,.150*s_,1.23),(.125*c,.170*s_,1.10),(.14*c+.02*math.sin(i),.18*s_,1.23-l*.7),(.13*c,.17*s_,1.23-l)],[.028,.034,.028,.004],'Lumpen',6); t.append(q)
    t.append(rohr('Gurt',[(.10,.20,2.03),(.165,.08,1.86),(.150,-.05,1.66),(.105,-.14,1.40),(.03,-.16,1.26)],.013,'Lumpen',6)); t.append(kasten('Schnalle',(.02,.055,.055),'Zahn',(.170,.05,1.81),(.7,0,0),.006,2))
    return [verbinde('Wesen_'+pose,t)]

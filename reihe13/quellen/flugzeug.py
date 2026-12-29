from figuren import *
mat('Kabine',None,(.62,.58,.50),r=.45); mat('Sitzstoff','Sitz',(.75,.85,1.1),kachel=.30,r=.92); mat('Plastik',None,(.30,.29,.27),r=.42); mat('PlastikDunkel',None,(.045,.045,.05),r=.4); mat('Teppich','Teppich',kachel=.8,r=1); mat('Tuch',None,(.75,.73,.68),r=.9); mat('Nachtglas',None,(.004,.007,.013),r=.06); mat('Schirm',None,(.35,.60,.75),e=1.3); mat('LampeWarm',None,(1,.76,.46),e=1.6); mat('Anschnallen',None,(1,.10,.02),e=6); mat('Chrom',None,(.6,.6,.6),r=.22,m=1); mat('Papier',None,(.7,.68,.6),r=.8); mat('Schrift',None,(.02,.02,.02),r=.7)
RT=.80; ROWS=range(-3,4); LX=(-3.3,3.35)            # Reihe 13 liegt bei x=0
def schrift(txt,g,ort,dreh,m='Schrift'):
    c=bpy.data.curves.new('t','FONT'); c.body=txt; c.size=g; c.extrude=.0006; c.align_x='CENTER'; c.align_y='CENTER'; o=bpy.data.objects.new('t',c); bpy.context.scene.collection.objects.link(o); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o); return fertig('Schrift',me,m,False,True,ort,dreh)
def bank():
    """Dreierbank, Ursprung = Boden unter der Mitte der Sitzkante hinten, Blick +X"""
    t=[]
    for i in(-1,0,1):
        y=i*.48; n=.16
        t.append(kasten('Kissen',(.46,.44,.13),'Sitzstoff',(.0,y,.43),(0,-.07,0),.045,4,.022))
        t.append(kasten('Lehne',(.10,.43,.60),'Sitzstoff',(-.275,y,.79),(0,-n,0),.045,4,.025)); t.append(kasten('Kopfteil',(.095,.36,.20),'Sitzstoff',(-.330,y,1.135),(0,-n,0),.04,4,.02)); t.append(kasten('Tuch',(.112,.27,.17),'Tuch',(-.332,y,1.165),(0,-n,0),.045,4,.02))
        # Rueckseite: Schale, Bildschirm, Klapptisch, Netz
        S_=Matrix.Translation((-.31,y,.70))@Matrix.Rotation(-n,4,'Y'); rot=(0,-n,0); p=lambda x,z,dy=0:tuple(S_@V((x,dy,z)))
        t+=[kasten('Schale',(.035,.445,.86),'Plastik',p(-.045,.12),rot,.03,3),kasten('Rahmen',(.02,.29,.19),'PlastikDunkel',p(-.066,.43),rot,.02,3),kasten('Bild',(.004,.235,.135),'Nachtglas',p(-.077,.44),rot,.003,1),kasten('Tisch',(.024,.405,.265),'Plastik',p(-.072,.165),rot,.02,3),kasten('Mulde',(.006,.34,.20),'Kabine',p(-.085,.155),rot,.003,1),kasten('Riegel',(.016,.02,.055),'Chrom',p(-.09,.300),rot,.006,2),kasten('Tasche',(.03,.40,.24),'PlastikDunkel',p(-.072,-.13),rot,.02,3),kasten('Heft',(.006,.17,.20),'Papier',p(-.078,-.04,.04),(0.06,-n,0),.002,1)]
    for y in(-.72,-.24,.24,.72): t+=[kasten('Armlehne',(.36,.045,.035),'Plastik',(-.06,y,.655),(0,.03,0),.016,3),kasten('Traeger',(.06,.035,.24),'PlastikDunkel',(-.20,y,.54),(0,0,0),.01,2)]
    for y in(-.5,.5): t+=[kasten('Fuss',(.42,.035,.05),'Chrom',(.02,y,.03),(0,0,0),.008,2),rohr('F1',[(-.18,y,.04),(-.10,y,.36)],.018,'Chrom'),rohr('F2',[(.2,y,.04),(.12,y,.36)],.018,'Chrom')]
    return verbinde('SM_Flug_Bank',t)
def kabine():
    prof=[(1.70,0),(1.77,.25),(1.80,.55),(1.79,.85),(1.745,1.15),(1.66,1.42),(1.55,1.60)]
    for s in(-1,1):
        b=bmesh.new(); import itertools
        # feine Teilung, Fenster ausgeschnitten
        r_=[]
        for i in range(len(prof)-1):
            for k in range(6): f=k/6; r_.append(tuple(prof[i][q]*(1-f)+prof[i+1][q]*f for q in(0,1)))
        r_.append(prof[-1]); nx=8
        g=[[b.verts.new((LX[0]+(LX[1]-LX[0])*i/nx,s*y,z)) for y,z in r_] for i in range(nx+1)]
        for i in range(nx):
            for k in range(len(r_)-1): b.faces.new((g[i][k],g[i+1][k],g[i+1][k+1],g[i][k+1]))
        w=neu('Wand',b,'Kabine'); mod(w,'SOLIDIFY',thickness=.05,offset=-1 if s<0 else 1); anwenden(w)
        cu=[]
        for r in ROWS:
            b=bmesh.new(); f=b.faces.new([b.verts.new((r*RT+.16+x,s*1.45,1.10+z)) for x,z in oval(.118,.165)]); e=bmesh.ops.extrude_face_region(b,geom=[f]); bmesh.ops.translate(b,verts=[v for v in e['geom'] if isinstance(v,bmesh.types.BMVert)],vec=(0,s*.6,0)); bmesh.ops.recalc_face_normals(b,faces=b.faces); cu.append(neu('c',b,'Kabine'))
        c=verbinde('schnitt',cu); mod(w,'BOOLEAN',object=c,operation='DIFFERENCE',solver='EXACT'); anwenden(w); bpy.data.objects.remove(c); w.data.materials.clear(); w.data.materials.append(MAT['Kabine']); [setattr(p,'use_smooth',abs(p.normal.x)<.5 and abs(p.normal.y)>.3) for p in w.data.polygons]
        for p in w.data.polygons: p.material_index=0
        t=[w]
        for r in ROWS:
            x=r*RT+.16; ne=math.radians(12)*s
            for a,bb,y,ra in((.128,.176,1.752,.013),(.120,.166,1.772,.012),(.205,.29,1.758,.005)):
                P=[(x+u,s*(y-(v)*.155 if True else y),1.10+v) for u,v in oval(a,bb,36)]; P=[(q[0],s*(y-.012-max(-.02,(q[2]-1.10)*.20)),q[2]) for q in P]; t.append(rohr('Ring',P+P[:2],ra,'Kabine',8))
            t.append(kasten('Glas',(.27,.006,.37),'Nachtglas',(x,s*1.83,1.10),(ne,0,0),0)); t.append(kasten('Rollo',(.225,.006,.09),'Tuch',(x,s*1.79,1.235),(ne,0,0),.003,1))
            t.append(kasten('Fuge',(.008,.012,1.5),'PlastikDunkel',(x-RT/2,s*1.80,.80),(0,0,0),0)) if 0 else None
        # Gepaeckfaecher
        for i in range(4):
            x=LX[0]+(LX[1]-LX[0])*(i+.5)/4; b=bmesh.new(); q=[(1.60,1.58),(1.30,1.56),(1.02,1.66),(.93,1.80),(.95,1.98),(1.08,2.10),(1.60,2.10)]; l=(LX[1]-LX[0])/4-.012
            A=[b.verts.new((x-l/2,s*y,z)) for y,z in q]; B=[b.verts.new((x+l/2,s*y,z)) for y,z in q]; b.faces.new(A); b.faces.new(B); [b.faces.new((A[k],A[(k+1)%7],B[(k+1)%7],B[k])) for k in range(7)]
            bmesh.ops.recalc_face_normals(b,faces=b.faces); bmesh.ops.bevel(b,geom=b.edges[:],offset=.022,segments=3,profile=.5,affect='EDGES',clamp_overlap=True); t.append(neu('Fach',b,'Kabine')); t.append(kasten('Griff',(.14,.02,.03),'Plastik',(x,s*.955,1.735),(0,0,0),.008,2))
        for r in ROWS:
            x=r*RT-.02; t.append(kasten('Service',(.46,.30,.022),'Plastik',(x,s*1.33,1.553),(0,0,0),.008,2))
            for k in(-1,0,1): t.append(kasten('Duese',(.045,.045,.025),'PlastikDunkel',(x+.12,s*1.33+k*.09,1.54),(0,0,0),.012,3)); t.append(kasten('Leselampe',(.035,.035,.014),'LampeWarm' if (r,s,k)==(0,1,0) else 'Tuch',(x+.02,s*1.33+k*.09,1.541),(0,0,0),.006,2))
            t.append(kasten('Zeichen',(.05,.09,.006),'Anschnallen',(x-.12,s*1.33,1.541),(0,0,0),.002,1))
        verbinde(f'SM_Flug_Seite_{"L" if s>0 else "R"}',t)
    t=[kasten('Boden',(LX[1]-LX[0],3.6,.06),'Teppich',(.02,0,-.03),f=0),kasten('Decke',(LX[1]-LX[0],2.3,.05),'Kabine',(.02,0,2.16),f=0)]
    for s in(-1,1): t.append(kasten('Lichtband',(LX[1]-LX[0]-.1,.06,.02),'LampeWarm',(.02,s*.93,2.115),f=0))
    for x in LX: t.append(kasten('Trennwand',(.06,3.6,2.2),'Kabine',(x,0,1.1),f=0))
    t+=[kasten('Tuer',(.03,.78,1.98),'Plastik',(LX[1]-.04,0,1.0),(0,0,0),.02,2),kasten('Griff',(.05,.05,.18),'Chrom',(LX[1]-.07,-.30,1.0),(0,0,0),.01,2)]
    verbinde('SM_Flug_Kabine',t)
def szene(mia_da=True,blick=-.95,offen=False):
    kabine(); b=bank()
    for r in ROWS:
        for s in(-1,1): kopie(b,(r*RT,s*1.0,0)); 
    b.hide_render=True; b.name='SM_Flug_Bank_Vorlage'
    if mia_da:
        m=mia(True,blick,offen); versetze(m,(-.10,1.47,.51)); hase((.13,1.42,.64),(0,-.12,-1.15))
if __name__=='__main__':
    welche=sys.argv[1]; SA=int(os.environ.get('SA','56')); szene(True,-1.05 if welche=='3' else -.95,welche=='3'); print('Dreiecke',dreiecke())
    if welche=='3':          # Absturz: Strom weg, Feuer am Fenster, Mia schaut dich an
        for m in('LampeWarm',): MAT[m].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=0
        MAT['Nachtglas'].node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(1,.20,.03,1); MAT['Nachtglas'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=.0
        MAT['Augapfel'].node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.9,.9,.8,1); MAT['Augapfel'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=1.2
        # Haare teilen sich: Straehnen vor den Augen weg
        licht('AREA',(.75,1.68,1.15),5,(1,.22,.03),.24,(-.1,1.0,.95)); licht('AREA',(-.75,1.68,1.15),2,(1,.22,.03),.24,(-.2,.6,.9)); licht('AREA',(.16,1.66,1.05),1.0,(1,.25,.04),.2,(-.1,1.5,.9))
        licht('SPOT',(.30,.60,.72),1.6,(.62,.80,1),.02,(-.10,1.45,1.03),30)
        bild('03_flugzeug_absturz',(.24,.90,1.09),(-.10,1.46,1.02),24,SA,rollen=.22,exp=.4)
    else:
        licht('AREA',(-.02,1.33,1.52),2.6,(1,.80,.55),.05,(.05,1.40,.6)); [licht('AREA',(x,0,2.09),3.2,(1,.78,.50),.9,(x,0,0)) for x in(-2,0,2)]; licht('AREA',(.10,1.76,1.12),2.2,(.25,.45,1),.2,(.0,1.0,.8))
        if welche=='1': bild('01_flugzeug_mia',(-.17,.86,1.20),(.22,1.52,.86),17,SA,exp=.35)
        else: bild('02_flugzeug_kabine',(-2.9,-.05,1.55),(1.2,.15,1.0),19,SA,exp=.6)

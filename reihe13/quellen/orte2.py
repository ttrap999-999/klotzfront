"""Die drei Orte der langen Story: Forsthaus, Schlafkammern, Schacht 13. Lokale Koordinaten in Metern."""
from orte import *
mat('Tapete',None,(.23,.20,.12),r=.85); mat('Kinderwand',None,(.16,.22,.30),r=.85); mat('Decke_Rot',None,(.22,.03,.03),r=.95); mat('Decke_Blau',None,(.04,.08,.20),r=.95); mat('Laken',None,(.48,.46,.40),r=.95); mat('Sahne',None,(.70,.62,.52),r=.6); mat('Wasser',None,(.006,.010,.010),r=.06); mat('Gruenlicht',None,(.15,1,.35),e=5); mat('Rotlicht',None,(1,.05,.02),e=6); mat('Holz_Dunkel',None,(.055,.032,.018),r=.7); mat('Klotz_Rot',None,(.55,.03,.02),r=.4); mat('Klotz_Gelb',None,(.75,.45,.03),r=.4); mat('Klotz_Blau',None,(.02,.12,.55),r=.4); mat('Klotz_Gruen',None,(.04,.38,.06),r=.4); mat('Gold_',None,(.75,.5,.15),r=.3,m=.8)
def wand(p,q,h,m,luecken=(),d=.18,name='Wand',z0=0):
    """Wand von p nach q mit Oeffnungen (von, bis, unten, oben) in Metern entlang der Wand"""
    p,q=V((*p,0)),V((*q,0)); r=(q-p).normalized(); w=math.atan2(r.y,r.x); L=(q-p).length; t=[]; a=0
    def st(x0,x1,u,o_):
        if x1-x0>.01 and o_-u>.01: c=p+r*(x0+x1)/2; t.append(kasten(name,(x1-x0,d,o_-u),m,(c.x,c.y,z0+(u+o_)/2),(0,0,w),0))
    for x0,x1,u,o_ in sorted(luecken): st(a,x0,0,h); st(x0,x1,0,u); st(x0,x1,o_,h); a=x1
    st(a,L,0,h); return t
def tisch(x,y,z,g=(1.5,.8),m='Holz_Dunkel',dr=0,h=.76):
    t=[kasten('Platte',(g[0],g[1],.05),m,(0,0,h),f=.01)]+[kasten('Bein',(.06,.06,h),m,(sx*(g[0]/2-.06),sy*(g[1]/2-.06),h/2),f=.006) for sx in(-1,1) for sy in(-1,1)]; o=verbinde('Moebel',t); o.location=(x,y,z); o.rotation_euler=(0,0,dr); return o
def stuhl(x,y,z,dr=0,m='Holz_Dunkel',kipp=0):
    t=[kasten('S',(.42,.42,.04),m,(0,0,.45),f=.01),kasten('L',(.04,.42,.48),m,(-.20,0,.72),(0,-.10,0),.01)]+[kasten('B',(.04,.04,.45),m,(sx*.18,sy*.18,.225),f=.005) for sx in(-1,1) for sy in(-1,1)]; o=verbinde('Moebel',t); o.location=(x,y,z+(.2 if kipp else 0)); o.rotation_euler=(kipp,0,dr); return o
def bett(x,y,z,dr=0,m='Rost',decke='Laken',g=(1.95,.88)):
    t=[kasten('Matratze',(g[0],g[1],.16),'Laken',(0,0,.46),(0,0,0),.05,3),kasten('Decke',(g[0]*.66,g[1]+.05,.10),decke,(g[0]*.16,0,.56),(0,.02,.03),.04,3),kasten('Kissen',(.34,.58,.12),'Laken',(-g[0]/2+.24,0,.59),(0,-.1,.08),.05,3)]
    for sx in(-1,1):
        t.append(rohr('Buegel',[(sx*g[0]/2,-g[1]/2,0),(sx*g[0]/2,-g[1]/2,.95),(sx*g[0]/2,g[1]/2,.95),(sx*g[0]/2,g[1]/2,0)],.022,m,6)); t+=[rohr('Stab',[(sx*g[0]/2,-g[1]/2+k*g[1]/5,.38),(sx*g[0]/2,-g[1]/2+k*g[1]/5,.95)],.010,m,5) for k in range(1,5)]
    o=verbinde('Moebel',t); o.location=(x,y,z); o.rotation_euler=(0,0,dr); return o
def bett_ph(x,y,z,dr=0,decke='Lumpen',s=1):
    """Eisenbett von Poly Haven mit eigener Matratze. Kopfende zeigt bei dr=0 nach +Y"""
    ph('old_bed_frame',(x,y,z),dr,s); t=[kasten('Matratze',(.80,1.84,.13),'Laken',(0,0,.52),(0,0,0),.05,3),kasten('Decke',(.86,1.15,.09),decke,(0,-.30,.60),(.02,.03,0),.04,3),kasten('Kissen',(.55,.32,.11),'Laken',(0,.70,.62),(.1,0,.05),.05,3)]; o=verbinde('Moebel',t); o.location=(x,y,z); o.rotation_euler=(0,0,dr); o.scale=(s,s,s)
def schein(x,y,z,dr,s=.55,txt=None):
    """Leuchtender Bildschirm vor dem Laptop-Display"""
    o=kasten('Schirm',(.44,.004,.30),'Gruenlicht' if txt else 'Schirm',(0,0,0),f=0); o.matrix_world=Matrix.Translation((x,y,z))@Matrix.Rotation(dr,4,'Z')@Matrix.Scale(s,4)@Matrix.Translation((0,.115,.335))@Matrix.Rotation(-.30,4,'X')
def klotz(x,y,m): kasten('Grossklotz',(.30,.30,.30),m,(x,y,.16),(0,0,rr(-.4,.4)),.02,2)
def schrank(x,y,z,g=(1.1,.5,1.9),m='Holz_Dunkel',dr=0):
    t=[kasten('K',g,m,(0,0,g[2]/2),f=.015)]+[kasten('T',(g[0]/2-.03,.025,g[2]-.14),m,(s*g[0]/4,-g[1]/2-.012,g[2]/2),f=.008) for s in(-1,1)]+[kasten('Kn',(.02,.03,.10),'Chrom',(s*.05,-g[1]/2-.035,g[2]/2),f=.004) for s in(-1,1)]; o=verbinde('Moebel',t); o.location=(x,y,z); o.rotation_euler=(0,0,dr); return o
def bh(x,y): return (.35*noise.noise(V((x*.16,y*.16,11)))+.05*fr((x*1.2,y*1.2,6)))*max(0,min(1,(math.hypot(x-4.5,y-2.2)-8.5)/4))
def huette():
    """Forsthaus auf einer Lichtung. Haus x 0..9, y -3.2..3.2, Boden 0.12. Tuer bei x=0."""
    gitter('SM_Huette_Boden',130,130,lambda u,v:(4+(u-.5)*64,(v-.5)*64,bh(4+(u-.5)*64,(v-.5)*64)),'Waldboden'); F=.12; t=[kasten('Dielen',(9.1,6.5,.12),'Bretter',(4.5,0,.06),f=0)]
    # Waende aus liegenden Balken
    lu={'v':[(2.6,3.8,0,2.1),(.7,1.7,.9,1.8),(4.7,5.7,.9,1.8)],'l':[(1.6,2.8,.9,1.8),(6.8,7.8,.9,1.8)],'r':[(2.3,3.7,.9,1.8)],'h':[(1.2,2.2,.9,1.8)]}
    W_=[((0,-3.2),(0,3.2),lu['v']),((0,3.2),(9,3.2),lu['l']),((0,-3.2),(9,-3.2),lu['r']),((9,-3.2),(9,3.2),lu['h'])]
    for p,q,l in W_:
        t+=wand(p,q,2.7,'Bretter',l,.16,z0=F); r=(V((*q,0))-V((*p,0))).normalized()
        for a,b,u,o_ in l:
            c=V((*p,0))+r*(a+b)/2; w=math.atan2(r.y,r.x)
            t+=[kasten('Rahmen',(b-a+.16,.24,.08),'Holz_Dunkel',(c.x,c.y,F+o_+.03),(0,0,w),.01,1)]+[kasten('Rahmen',(.08,.24,o_-u),'Holz_Dunkel',tuple(V((*p,F+(u+o_)/2))+r*k),(0,0,w),.01,1) for k in(a-.03,b+.03)]
            if u: t+=[kasten('Sprosse',(b-a,.05,.04),'Holz_Dunkel',(c.x,c.y,F+(u+o_)/2),(0,0,w),0),kasten('Sprosse',(.04,.05,o_-u),'Holz_Dunkel',(c.x,c.y,F+(u+o_)/2),(0,0,w),0)]
    t+=wand((5.6,-3.12),(5.6,3.12),2.7,'Bretter',[(3.9,5.1,0,2.1)],.12,z0=F)
    for s in(-1,1): t.append(kasten('Dach',(10.4,4.35,.12),'Bretter',(4.5,s*1.95,3.72),(-s*.42,0,0),0))
    for x in(0,9):                      # Giebel
        b=bmesh.new(); A=[[b.verts.new((x+d,y,z)) for y,z in((-3.25,2.8),(3.25,2.8),(0,4.35))] for d in(-.07,.07)]; b.faces.new(A[0]); b.faces.new(A[1][::-1]); [b.faces.new((A[0][k],A[1][k],A[1][(k+1)%3],A[0][(k+1)%3])) for k in range(3)]; bmesh.ops.recalc_face_normals(b,faces=b.faces); t.append(neu('Giebel',b,'Bretter'))
    t+=[kasten('Balken',(.16,6.5,.18),'Holz_Dunkel',(x,0,2.75),f=.01) for x in(1.5,3.7,7.3)]; t.append(kasten('Schornstein',(.7,.7,2.6),'Klippe',(6.6,2.0,4.4),f=.02)); t.append(kasten('Stufe',(.9,1.6,.07),'Bretter',(-.5,0,.035),f=0)); verbinde('SM_Huette_Haus',t)
    # Funktisch, Ofen, Regal, Stuehle
    tisch(3.0,-2.65,F,(1.9,.8)); ph('vintage_radio_transceiver',(2.6,-2.68,F+.79),pi); ph('classic_laptop',(3.62,-2.62,F+.79),pi-.25,.55); schein(3.62,-2.62,F+.79,pi-.25,.55)
    ph('painted_wooden_chair_01',(3.0,-1.75,F),.15); ph('painted_wooden_chair_01',(1.3,-1.0,F+.24),.6,1,(pi/2,0)); ph('painted_wooden_cabinet',(1.0,2.78,F),0); tisch(3.0,1.0,F,(1.1,.8)); ph('barrel_stove',(4.75,2.6,F),0); rohr('Moebel',[(4.75,2.75,F+.7),(4.75,2.75,3.3)],.075,'Rost',10); kasten('Moebel',(.36,.36,.05),'Glut',(4.75,2.6,F+.42),f=0)
    ph('wooden_bookshelf_worn',(5.2,-2.05,F),-pi/2); ph('vintage_grandfather_clock_01',(5.28,0,F),-pi/2); ph('bull_head',(.9,2.8,F+1.18),.3); ph('vintage_flashlight',(3.3,.8,F+.79),2.2); ph('cardboard_box_01',(.55,-2.6,F),.4)
    for i in range(22): kasten('Buch',(.20,rr(.03,.06),rr(.2,.27)),('Koffer0','Koffer4','Decke_Blau','Holz_Dunkel')[int(rr(0,4))],(5.22,-2.55+i%11*.09,F+(.42 if i<11 else 1.10)+.14),(rr(-.1,.1),0,0),0)
    # Schlafzimmer mit Tresor
    ph('GothicBed_01',(7.88,-2.0,F),-pi/2); ph('painted_wooden_cabinet_02',(6.32,2.76,F),0); ph('painted_wooden_nightstand',(8.62,.15,F),-pi/2); kasten('Teppich',(1.8,1.3,.015),'Decke_Blau',(7.2,.2,F+.008),(0,0,.1),0); ph('hanging_picture_frame_01',(8.88,1.6,1.5),-pi/2,.8)
    t=[kasten('Sockel',(.66,.52,.5),'Holz_Dunkel',(7.7,2.82,F+.25),f=.01),kasten('Tresor',(.58,.5,.56),'Rost',(7.7,2.82,F+.78),f=.03),kasten('Tuer',(.46,.03,.44),'PlastikDunkel',(7.7,2.555,F+.78),f=.01)]+[rohr('Rad',[(7.60+k*.10,2.55,F+.655),(7.60+k*.10,2.505,F+.655)],.034,'Chrom',14) for k in range(3)]+[rohr('Speiche',[(7.7-.13*math.cos(k*pi/3),2.49,F+.86-.13*math.sin(k*pi/3)),(7.7+.13*math.cos(k*pi/3),2.49,F+.86+.13*math.sin(k*pi/3))],.011,'Chrom',8) for k in range(3)]+[rohr('Nabe',[(7.7,2.55,F+.86),(7.7,2.47,F+.86)],.035,'Chrom',12)]; verbinde('Moebel',t)
    # Schuppen mit Generator
    t=wand((2.2,7.6),(2.2,10.6),2.3,'Bretter',d=.12)+wand((6.6,7.6),(6.6,10.6),2.3,'Bretter',d=.12)+wand((2.2,10.6),(6.6,10.6),2.3,'Bretter',d=.12)+[kasten('Dach',(4.9,3.7,.09),'Bretter',(4.4,9.1,2.42),(.09,0,0),0)]; verbinde('SM_Huette_Schuppen',t)
    ph('portable_generator',(4.4,9.6,0),0,1.25); ph('barrel_03',(6.15,9.75,0)); ph('wooden_crate_01',(2.75,10.1,0),.2); ph('rusted_spade_01',(3.2,10.42,0),0,1,(-.12,0)); ph('metal_jerrycan',(-2.75,5.6,0),1.2); ph('metal_jerrycan',(11.6,-7.4,0),.4); ph('wooden_axe',(-3.9,4.45,.75),0,1.3,(.5,.4)); ph('tree_stump_01',(-2.2,8.6,-.05),.5,.8); ph('trashbag',(9.6,2.2,0),0)
    unterholz([(-9,7.5),(16,6.5),(15.5,-5.5),(1,-11.5),(-9.5,-7),(8,13.2)],bh,2)
    for i in range(40): r=i%10; rohr('Scheit',[(-4.4,4.6+r*.21+(.1 if i//10%2 else 0),.11+i//10*.19),(-3.4,4.6+r*.21+(.1 if i//10%2 else 0),.11+i//10*.19)],.095,'Rinde',7)
    t=[rohr('Brunnen',[(1.0*math.cos(k*pi/12),1.0*math.sin(k*pi/12),.4) for k in range(25)],.30,'Klippe',10)]+[kasten('P',(.12,.12,2.0),'Bretter',(0,s*1.05,1.1),f=.01) for s in(-1,1)]+[rohr('Winde',[(0,-1.05,1.8),(0,1.05,1.8)],.09,'Rinde',8),rohr('Seil',[(0,.1,1.8),(0,.1,.2)],.014,'Lumpen',5)]; o=verbinde('SM_Huette_Brunnen',t); o.location=(12.8,-9.2,0)
    lampe((-.55,1.15,.0),True,35); lampe((3.35,1.0,F+.79),False)
    bs=[baum(h,40+i) for i,h in enumerate((12,14,10))]; n=0
    while n<78:
        x,y=rr(-20,28),rr(-24,24)
        if math.hypot(x-4.5,y-.6)<13.4 or (x<0 and abs(y)<2.8): continue
        n+=1; kopie(bs[n%3],(x,y,bh(x,y)-.1),(rr(-.05,.05),rr(-.05,.05),rr(0,6)),rr(.8,1.25))
    [setattr(b_,'location',(60+i*5,0,0)) for i,b_ in enumerate(bs)]
RAEUME=[(2,8.5),(10,16.5),(18,24.5)]
def kammern():
    """Gang x 0..27 mit sechs Raeumen, jeder sieht aus wie eine Erinnerung. Stahltuer am Ende bei x=27."""
    t=[kasten('Boden',(30.4,13.2,.2),'Betonboden',(14.2,0,-.1),f=0),kasten('Decke',(30.4,13.2,.2),'Beton',(14.2,0,2.8),f=0)]
    for s in(-1,1):
        t+=wand((0,s*1.3),(29.2,s*1.3),2.7,'Beton',[((a+b)/2-.6,(a+b)/2+.6,0,2.1) for a,b in RAEUME],.2)
        for k,(a,b) in enumerate(RAEUME):
            m=('Kinderwand','Beton','Bretter')[k] if s>0 else ('Tapete','Laken','Beton')[k]; i=s*1.42; u=s*6.3
            t+=wand((a,i),(a,u),2.7,m,d=.2)+wand((b,i),(b,u),2.7,m,d=.2)+wand((a-.1,u),(b+.1,u),2.7,m,d=.2)
            for q in(-.66,.66): t.append(kasten('Zarge',(.10,.30,2.14),'Rost',((a+b)/2+q,s*1.3,1.07),f=.01))
            t.append(kasten('Zarge',(1.42,.30,.10),'Rost',((a+b)/2,s*1.3,2.14),f=.01)); t.append(schrift('13',.34,((a+b)/2,s*1.19,2.40),(pi/2,0,0 if s>0 else pi),'Streifen'))
    t+=wand((0,-1.3),(0,1.3),2.7,'Beton',d=.2)+wand((29.2,-1.3),(29.2,1.3),2.7,'Beton',d=.2)+wand((27,-1.3),(27,1.3),2.7,'Beton',[(.5,2.1,0,2.35)],.25)
    for z,r in((2.45,.06),(2.30,.035)): t.append(rohr('Leitung',[(.2,-1.08,z),(29,-1.08,z)],r,'Rost',8))
    verbinde('SM_Kammern_Bau',t)
    for i in range(6): x=1.4+i*5; kasten('Leuchte',(.9,.16,.07),'Rost',(x,0,2.64),f=.01); kasten('Roehre',(.8,.05,.03),'Kaltlicht' if i in(0,2,4) else 'Tuch',(x,0,2.59),f=0)
    # 1 Kinderzimmer (links vorne)
    bett_ph(3.1,5.2,0,0,'Decke_Blau',.9); kasten('Teppich',(2.4,1.8,.015),'Decke_Rot',(5.2,3.6,.01),(0,0,.2),0); ph('painted_wooden_cabinet',(7.6,5.85,0),0); ph('rubber_duck_toy',(7.4,5.8,1.18),.4); ph('standing_chalkboard_01',(4.0,2.1,0),2.6,.9); ph('cardboard_box_01',(7.9,4.6,0),.4); klotz(4.3,4.7,'Klotz_Rot'); klotz(5.0,4.9,'Klotz_Gelb'); klotz(5.7,4.9,'Klotz_Blau'); klotz(6.4,4.7,'Klotz_Gruen'); tisch(7.7,2.6,0,(.9,.6),'Tuch',pi/2,.55); ph('painted_wooden_chair_01',(6.9,2.7,0),pi/2,.8)
    for i in range(14): x,y=rr(4,6.4),rr(2.9,4.6); kasten('Bauklotz',(.09,.09,.09),f'Koffer{i%5}',(x,y,.06),(0,0,rr(0,2)),.006,1)
    for i in range(6): kasten('Zeichnung',(.30,.004,.21),'Papier',(4.2+i*.45,6.18,1.45+.12*math.sin(i*3)),(0,rr(-.12,.12),0),0)
    # 2 Wartehalle am Flughafen (links Mitte)
    b=bank()
    for x,y,d in((11.6,3.0,0),(11.6,4.9,0)): kopie(b,(x,y,0),(0,0,d))
    b.location=(0,0,-50); kasten('Tafel',(2.6,.10,1.0),'PlastikDunkel',(13.2,6.12,2.0),f=.02); schrift('FLUG 1313',.24,(13.2,6.05,2.22),(pi/2,0,0),'Anschnallen'); schrift('REIHE 13  EINSTEIGEN',.15,(13.2,6.05,1.92),(pi/2,0,0),'Anschnallen'); schrift('SITZ B FEHLT NOCH',.15,(13.2,6.05,1.68),(pi/2,0,0),'Anschnallen'); tisch(15.6,2.0,0,(1.3,.6),'Kabine',0,1.0); ph('korean_public_payphone_01',(15.6,1.95,1.02),pi); ph('metal_office_desk',(15.95,4.9,0),-pi/2); ph('Television_01',(16.0,4.75,.79),-pi/2); kasten('Schirm',(.004,.36,.27),'Gruenlicht',(15.745,4.80,1.04),f=0); ph('classic_laptop',(15.95,5.5,.79),-pi/2-.3,.55); schein(15.95,5.5,.79,-pi/2-.3); ph('SchoolChair_01',(15.0,5.6,0),pi/2+.4); ph('WetFloorSign_01',(14.2,3.2,0),.5); ph('trashbag',(10.6,6.0,0),1)
    # 3 Schlafsaal der Bergleute (links hinten)
    for i in range(3):
        for z in(0,1.12): bett_ph(19.2+i*1.9,5.15,z,0,'Lumpen')
    tisch(23.6,2.6,0,(1.1,.7),'Bretter',pi/2); ph('Lantern_01',(23.7,2.95,.79),0,1.35); ph('picke_dirty_01',(18.4,2.0,0),pi/2,1,(-.15,0)); ph('old_gas_mask',(23.6,2.1,.86),0,1,(1.5,0)); ph('wooden_crate_01',(19.6,1.85,0),0); ph('painted_wooden_chair_01',(23.0,2.7,0),pi/2)
    # 4 Geburtstag (rechts vorne)
    tisch(5.2,-4.1,0,(3.2,.95),'Laken')
    for i in range(6): ph('SchoolChair_01',(4.1+(i%3)*1.1,-4.1+(.85 if i<3 else -.85),0),0 if i<3 else pi,.9)
    ph('strawberry_chocolate_cake',(5.2,-4.1,.79),0,2.0); t=[rohr('Kerze',[(.13*math.cos(k*.9),.13*math.sin(k*.9),.13),(.13*math.cos(k*.9),.13*math.sin(k*.9),.27)],.010,'Klotz_Rot' if k%2 else 'Tuch',6) for k in range(7)]+[rohr('Licht',[(.13*math.cos(k*.9),.13*math.sin(k*.9),.275),(.13*math.cos(k*.9),.13*math.sin(k*.9),.30)],[.009,.003],'Kern',6) for k in range(7)]; o=verbinde('Torte',t); o.location=(5.2,-4.1,.79)
    ph('portable_cassette_player',(3.95,-4.1,.79),pi/2+.2,1.6); t=[rohr('Klingel',[(6.55,-4.1,.80),(6.55,-4.1,.84),(6.55,-4.1,.875)],[.055,.045,.012],'Gold_',16),rohr('K',[(6.55,-4.1,.87),(6.55,-4.1,.90)],.010,'Chrom',8)]; verbinde('Klingel',t); ph('rubber_duck_toy',(7.9,-5.6,0),2); ph('trashbag',(2.6,-2.0,0),0)
    for i in range(24): x=2.4+i*.25; b_=bmesh.new(); [b_.verts.new(q) for q in((-.10,0,0),(.10,0,0),(0,0,-.24))]; b_.faces.new(b_.verts[:]); o=neu('Wimpel',b_,f'Koffer{i%5}'); mod(o,'SOLIDIFY',thickness=.006); anwenden(o); o.location=(x,-6.14,2.35-.18*math.sin((i%8)/7*pi))
    # 5 Krankenstation (rechts Mitte)
    for i in range(3):
        bett_ph(11.2+i*2.05,-5.05,0,pi,'Laken')
        if i<2: gitter('Vorhang',26,6,lambda u,v,i=i:(12.2+i*2.05+.06*math.sin(u*44),-3.7-u*2.4,.25+v*1.9),'Laken')
    ph('metal_office_desk',(15.25,-1.98,0),0); ph('classic_laptop',(15.0,-1.95,.79),.2,.55); schein(15.0,-1.95,.79,.2); ph('medical_box',(15.8,-1.95,.79),.3); ph('wheelchair_01',(11.2,-2.3,0),.7); ph('painted_wooden_nightstand',(16.05,-3.6,0),-pi/2); ph('clipboard',(16.05,-3.6,.63),.4)
    # 6 Archiv (rechts hinten)
    r=regal(4.8,2.5); r.location=(0,0,-50); r.name='Regal_V'
    for y in(-6.05,-3.9):
        kopie(r,(18.7,y,0))
        for k in range(4):
            for i in range(26): kasten('Akte',(rr(.05,.09),.26,rr(.28,.36)),('Koffer0','Koffer4','Decke_Blau','Holz_Dunkel')[int(rr(0,4))],(18.95+i*.175,y+.35,.145+k*2.3/3.6+.17),(0,rr(-.10,.10),0),0)
    ph('metal_office_desk',(23.3,-1.98,0),0); ph('Television_01',(23.2,-1.9,.79),0); kasten('Schirm',(.36,.004,.27),'Gruenlicht',(23.15,-2.155,1.04),f=0); ph('binder_notebook',(24.0,-2.1,.79),.2); ph('SchoolChair_01',(23.9,-2.85,0),pi+.4); ph('cardboard_box_01',(18.7,-2.2,0),.3); ph('cardboard_box_01',(18.65,-2.75,0),1.2); ph('trashbag',(24.0,-6.0,0),0)
    for i,x,y,z,d in(('korean_fire_extinguisher_01',9.25,1.02,0,0),('WetFloorSign_01',17.1,-.85,0,.4),('trashbag',.45,.85,0,1),('security_camera_01',26.6,.9,2.25,pi/2),('street_rat',7.4,-.9,0,1),('street_rat',22.8,.95,0,3),('wheelchair_01',9.3,-.78,0,2.2)): ph(i,(x,y,z),d,1.5 if i=='street_rat' else .8 if i=='wheelchair_01' else 1)
    for i in range(34): x=rr(1,26); kasten('Papier',(.21,.297,.002),'Papier',(x,rr(-1,1),.004+i*.0001),(0,0,rr(0,6)),0)
# ---- Schacht 13: festes Labyrinth aus 8 x 6 Feldern zu je 3 m, x 0..24, y -9..9
NX,NY,FE=8,6,3.0; _r=random.Random(1313); OFFEN=set()
def kante(a,b): return (min(a,b),max(a,b))
def nachbarn(c): return [(c[0]+i,c[1]+j) for i,j in((1,0),(-1,0),(0,1),(0,-1)) if 0<=c[0]+i<NX and 0<=c[1]+j<NY]
_st,_ge=[(0,2)],{(0,2)}
while _st:
    n=[q for q in nachbarn(_st[-1]) if q not in _ge]
    if not n: _st.pop(); continue
    q=_r.choice(n); OFFEN.add(kante(_st[-1],q)); _ge.add(q); _st.append(q)
_zu=[kante((i,j),q) for i in range(NX) for j in range(NY) for q in nachbarn((i,j)) if (i,j)<q and kante((i,j),q) not in OFFEN]; _r.shuffle(_zu); OFFEN|=set(_zu[:11])      # elf Durchbrueche: man kann dem Wesen ausweichen
def feld(c): return ((c[0]+.5)*FE,(c[1]-NY/2+.5)*FE)
def route(a,b):
    vor={a:None}; q=[a]
    for c in q:
        for n in nachbarn(c):
            if n not in vor and kante(c,n) in OFFEN: vor[n]=c; q.append(n)
    p=[b]
    while vor[p[-1]] is not None: p.append(vor[p[-1]])
    return p[::-1]
START_F,LIFT_F,VENTILE=(0,2),(7,3),[(1,5),(3,0),(6,5)]
def runde():
    """Weg des Wesens: vom Aufzug an allen Ventilen vorbei und zurueck, nur Ecken"""
    ziel=[LIFT_F]+VENTILE[::-1]+[(4,2),LIFT_F]; p=[LIFT_F]
    for a,b in zip(ziel,ziel[1:]): p+=route(a,b)[1:]
    e=[p[0]]+[b for a,b,c in zip(p,p[1:],p[2:]) if (b[0]-a[0],b[1]-a[1])!=(c[0]-b[0],c[1]-b[1])]+[p[-1]]; return e
def schacht():
    def fw(name,a,b,s):
        """Felswand als dicke, zerklueftete Platte"""
        a,b=V((*a,0)),V((*b,0)); r=(b-a).normalized(); n=V((-r.y,r.x,0)); L=(b-a).length+.5; a=a-r*.25; o=[]
        def P(u,v):
            w=2*pi*v; x=.27*math.cos(w); d=1+.45*noise.noise(V((a.x+u*L,a.y*1.7+x,v*6+s)))+.10*fr((a.x*2+u*L*3,v*14,s+a.y)); y=(abs(math.sin(w))**.3)*math.copysign(1,math.sin(w)); return a+r*(u*L)+n*(x*d)+V((0,0,1.35+1.55*y))
        return gitter(name,max(4,int(L*3)),18,P,'Fels')
    t=[]; s=0
    for i in range(NX):
        for j in range(NY):
            x,y=i*FE,(j-NY/2)*FE
            if i+1<NX and kante((i,j),(i+1,j)) not in OFFEN: t.append(fw('W',(x+FE,y),(x+FE,y+FE),s)); s+=1
            if j+1<NY and kante((i,j),(i,j+1)) not in OFFEN: t.append(fw('W',(x,y+FE),(x+FE,y+FE),s)); s+=1
    for p,q in(((0,-9),(24,-9)),((0,9),(24,9)),((0,-9),(0,9)),((24,-9),(24,9))): t.append(fw('W',p,q,s)); s+=1
    verbinde('SM_Schacht_Waende',t)
    gitter('SM_Schacht_Decke',90,70,lambda u,v:(-.4+u*24.8,-9.4+v*18.8,2.62+.16*noise.noise(V((u*22,v*17,3)))+.06*fr((u*50,v*40,2))),'Fels'); gitter('SM_Schacht_Boden',90,70,lambda u,v:(-.4+u*24.8,-9.4+v*18.8,.05*noise.noise(V((u*22,v*17,8)))+.02*fr((u*60,v*50,2))),'Matsch'); kasten('SM_Schacht_Wasser',(24.6,18.6,.01),'Wasser',(12,0,.012),f=0)
    t=[]
    for i in range(NX):
        for j in range(NY):
            x,y=feld((i,j))
            ns=any(kante((i,j),(i,j+q)) in OFFEN for q in(1,-1)); ow=any(kante((i,j),(i+q,j)) in OFFEN for q in(1,-1))
            if ns==ow or (i,j) in VENTILE+[LIFT_F] or (i+j)%2: continue      # Stuetzen nur quer zu geraden Gaengen
            for q in(-1,1): t.append(kasten('Stempel',(.16,.16,2.5),'Bretter',(x+(q*1.05 if ns else 0),y+(0 if ns else q*1.05),1.25),(0,0,0),.012,1))
            t.append(kasten('Kappe',(2.4,.18,.18) if ns else (.18,2.4,.18),'Bretter',(x,y,2.45),(0,0,0),.012,1))
    for v_,(i,j) in enumerate(VENTILE): x,y=feld((i,j)); q=1 if j>2 else -1; t+=[rohr('Rohr',[(x-.45,y+q*1.02,0),(x-.45,y+q*1.02,2.7)],.10,'Rost',12),rohr('Rohr',[(x-.45,y+q*1.02,1.25),(x+.3,y+q*1.02,1.25),(x+.3,y+q*1.02,2.7)],.07,'Rost',12),kasten('Lampe',(.10,.08,.10),'Rotlicht',(x+.3,y+q*.92,1.75),f=.02)]
    x,y=feld(LIFT_F); y-=.35                # Kaefig, offen nach +Y, denn von dort kommt der Gang
    for sx in(-1,1): t+=[rohr('Stange',[(x+sx*.95,y-.9+k*.2,0),(x+sx*.95,y-.9+k*.2,2.5)],.016,'Rost',5) for k in range(9)]
    t+=[kasten('Rahmen',(2.05,.10,.12),'Rost',(x,y+.95,2.46),f=.01),kasten('Boden',(1.9,1.8,.06),'Rost',(x,y,.03),f=0),schrift('SCHACHT 13',.22,(x,y+1.01,2.46),(pi/2,0,pi),'Tuch')]; verbinde('SM_Schacht_Ausbau',t)
    for i,c,dx,dy,k in(('picke_dirty_01',(1,4),.95,-.95,(-.12,0)),('wooden_crate_01',(3,1),.85,-.95,(0,0)),('barrel_03',(6,4),-.85,.85,(0,0)),('rusted_spade_01',(4,3),-.95,.95,(.12,0)),('street_rat',(2,4),.6,.6,(0,0)),('old_gas_mask',(0,4),.8,.8,(1.5,0))): x,y=feld(c); ph(i,(x+dx,y+dy,.04),dx*3,1.5 if i=='street_rat' else 1,k)
    for c in((0,2),(2,1),(4,4),(7,2)): x,y=feld(c); lampe((x+.95,y+.95,.04),True,20)
if __name__=='__main__':
    w=sys.argv[1]; SA=int(os.environ.get('SA','56')); N_=(.022,.034,.050)
    if w=='huette': huette(); licht('SUN',(0,0,20),.6,(.50,.68,1),.08,(9,6,0)); nebel(.018,(.55,.68,.82),(4,0,8),(70,70,22),.3); licht('POINT',(3,0,2.4),55,(1,.62,.28),.1); licht('SPOT',(-8,-1.4,1.6),240,(.85,.93,1),.04,(0,1,1.2),38); bild('10_forsthaus',(-8.2,-2.6,1.65),(3.4,.5,1.75),21,SA,N_,exp=1.3)
    if w=='huette_innen': huette(); licht('POINT',(3,.2,2.45),70,(1,.62,.28),.08); licht('SPOT',(.6,1.5,1.6),50,(.85,.93,1),.04,(3.4,-2.6,1.0),46); f=wesen('steht'); versetze(f,(2.9,-4.6,0),(0,0,pi/2),.86); licht('AREA',(3.2,-4.0,2.6),12,(.4,.6,1),.4,(3,-4.6,1.8)); bild('11_forsthaus_funk',(1.1,1.9,1.62),(3.6,-2.6,1.28),19,SA,(.01,.015,.025),exp=1.5)
    if w=='kammern': kammern(); f=mia(False,0); versetze(f,(21,.1,.56),(0,0,0)); nebel(.03,(.7,.85,.85),(14,0,1.4),(29,13,2.7),.3); [licht('AREA',(x,0,2.55),26,(.68,.88,.95),.7,(x,0,0)) for x in(1.4,11.4,21.4)]; licht('AREA',(5.2,-3.6,2.6),30,(1,.6,.3),.8,(5.2,-4.1,0)); licht('SPOT',(.8,-.3,1.5),60,(.9,.96,1),.03,(10,0,1.1),40); bild('12_schlafkammern',(.6,-.35,1.62),(12,.1,1.35),20,SA,exp=.8)
    if w=='kinderzimmer': kammern(); f=mia(False,0); versetze(f,(7.0,5.2,.56),(0,0,-2.3)); licht('POINT',(5.2,3.9,2.4),45,(.70,.80,1),.1); licht('SPOT',(5.2,1.6,1.6),60,(1,.93,.82),.03,(4.0,5.4,.9),50); bild('13_kinderzimmer',(5.3,1.5,1.6),(5.0,6.0,1.05),18,SA,exp=1.5)
    R={'wartehalle':('15_wartehalle',(10.4,1.5),(15.8,4.2),(.65,.85,1)),'schlafsaal':('16_schlafsaal',(18.4,1.4),(21.6,5.4),(1,.72,.42)),'geburtstag':('17_geburtstag',(2.5,-1.5),(5.6,-4.4),(1,.66,.36)),'krankenstation':('18_krankenstation',(10.4,-1.4),(14.6,-4.6),(.75,1,.92)),'archiv':('19_archiv',(18.5,-1.4),(23.2,-3.2),(.8,.95,.9))}
    if w in R:
        n,a,b,c=R[w]; kammern(); mx,my=(13.25 if a[0]<17 and a[0]>9 else 21.25 if a[0]>17 else 5.25),(3.9 if a[1]>0 else -3.9); licht('POINT',(mx,my,2.35),48,c,.12); licht('SPOT',(*a,1.6),55,(1,.95,.86),.03,(*b,.9),50); bild(n,(*a,1.62),(*b,.95),17,SA,exp=1.9)
    if w=='schlafzimmer': huette(); licht('POINT',(7.4,0,2.4),40,(1,.62,.28),.08); licht('SPOT',(6.2,-1.0,1.6),45,(.85,.93,1),.04,(7.7,2.8,1.0),50); bild('20_tresor',(6.9,-.2,1.62),(7.45,2.7,.95),20,SA,(.01,.015,.025),exp=1.7)
    if w=='schacht': schacht(); x,y=feld((0,2)); p=route(START_F,LIFT_F); q=[feld(c) for c in p[:4]]; print(p,runde()); f=wesen('steht'); versetze(f,(*q[2],0),(0,0,-pi/2),.86); nebel(.02,(.6,.8,.75),(12,0,1.4),(25,19,2.7),.3); licht('SPOT',(x+.15,y-1.0,1.5),230,(.88,.96,1),.03,(*q[2],1.3),56); licht('AREA',(q[2][0],q[2][1]+.8,2.4),30,(.3,.7,.6),.4,(*q[1],.8)); bild('14_schacht13',(x+.05,y-1.1,1.6),(*q[2],1.35),18,SA,exp=.8)
    print('Dreiecke',dreiecke())

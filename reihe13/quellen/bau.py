"""Bausteine fuer alle Orte. Meter, X = vorne, Y = links, Z = oben."""
import bpy,bmesh,math,os,random,sys
from mathutils import Vector,Matrix,noise
H=os.path.dirname(os.path.abspath(__file__)); TEXD=H+'/../assets/Texturen'
bpy.ops.wm.read_factory_settings(use_empty=True)
V=Vector; pi=math.pi; MAT={}; KACHEL={}
def mat(n,tex=None,farbe=(1,1,1),r=None,m=None,e=0,kachel=1,nor=1,trans=0,haar=False):
    """tex = Texturname, farbe = Toenung oder reine Farbe, kachel = Meter pro Wiederholung"""
    if n in MAT: return MAT[n]
    a=bpy.data.materials.new('MI_'+n); a.use_nodes=True; t=a.node_tree; b=t.nodes['Principled BSDF']; L=t.links.new; N=t.nodes.new; KACHEL[n]=kachel
    if tex:
        def bild(s,f): i=N('ShaderNodeTexImage'); i.image=bpy.data.images.load(f'{TEXD}/T_{tex}_{s}.jpg',check_existing=True); i.image.colorspace_settings.name=f; return i.outputs[0]
        mi=N('ShaderNodeMixRGB'); mi.blend_type='MULTIPLY'; mi.inputs[0].default_value=1; mi.inputs[2].default_value=(*farbe,1); L(bild('BC','sRGB'),mi.inputs[1]); L(mi.outputs[0],b.inputs['Base Color'])
        se=N('ShaderNodeSeparateColor'); L(bild('ORM','Non-Color'),se.inputs[0]); L(se.outputs[1],b.inputs['Roughness']); L(se.outputs[2],b.inputs['Metallic'])
        s2=N('ShaderNodeSeparateColor'); L(bild('N','Non-Color'),s2.inputs[0]); iv=N('ShaderNodeMath'); iv.operation='SUBTRACT'; iv.inputs[0].default_value=1; L(s2.outputs[1],iv.inputs[1])
        co=N('ShaderNodeCombineColor'); L(s2.outputs[0],co.inputs[0]); L(iv.outputs[0],co.inputs[1]); L(s2.outputs[2],co.inputs[2]); nm=N('ShaderNodeNormalMap'); nm.inputs[0].default_value=nor; L(co.outputs[0],nm.inputs[1]); L(nm.outputs[0],b.inputs['Normal'])
        if r is not None: t.links.remove(b.inputs['Roughness'].links[0]); b.inputs['Roughness'].default_value=r
        if m is not None: t.links.remove(b.inputs['Metallic'].links[0]); b.inputs['Metallic'].default_value=m
    else: b.inputs['Base Color'].default_value=(*farbe,1); b.inputs['Roughness'].default_value=.5 if r is None else r; b.inputs['Metallic'].default_value=m or 0
    if e: b.inputs['Emission Color'].default_value=(*farbe,1); b.inputs['Emission Strength'].default_value=e
    if trans: b.inputs['Transmission Weight'].default_value=trans; b.inputs['IOR'].default_value=1.2
    MAT[n]=a; return a
OBJ={}
def neu(name,bm,m,glatt=True,uv=True,ort=(0,0,0),dreh=(0,0,0)):
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return fertig(name,me,m,glatt,uv,ort,dreh)
def fertig(name,me,m,glatt=True,uv=True,ort=(0,0,0),dreh=(0,0,0)):
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); o.location=ort; o.rotation_euler=dreh
    me.materials.append(MAT[m]); [setattr(p,'use_smooth',glatt) for p in me.polygons]
    if uv: wuerfeluv(o,KACHEL[m])
    return o
def wuerfeluv(o,k):
    me=o.data; l=me.uv_layers.get('UV') or me.uv_layers.new(name='UV'); s=random.Random(o.name).uniform(0,1)
    for p in me.polygons:
        n=p.normal; a=max(range(3),key=lambda i:abs(n[i]))
        for li in p.loop_indices: c=me.vertices[me.loops[li].vertex_index].co; u=((c.y,c.z),(c.x,c.z),(c.x,c.y))[a]; l.data[li].uv=(u[0]/k+s,u[1]/k+s)
def mod(o,typ,**k):
    m=o.modifiers.new(typ,typ); [setattr(m,a,b) for a,b in k.items()]; return m
def anwenden(o):
    dg=bpy.context.evaluated_depsgraph_get(); dg.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); alt=o.data; o.modifiers.clear(); o.data=me; return o
def kasten(name,g,m,ort=(0,0,0),dreh=(0,0,0),f=.01,seg=2,bauch=0,uv=True):
    """Kasten mit runden Kanten; bauch > 0 = Polster"""
    b=bmesh.new(); bmesh.ops.create_cube(b,size=1); [setattr(v,'co',V((v.co.x*g[0],v.co.y*g[1],v.co.z*g[2]))) for v in b.verts]
    if f: bmesh.ops.bevel(b,geom=b.edges[:],offset=min(f,min(g)*.49),segments=seg,profile=.5,affect='EDGES',clamp_overlap=True)
    if bauch:
        bmesh.ops.subdivide_edges(b,edges=[e for e in b.edges if e.calc_length()>.08],cuts=5,use_grid_fill=True)
        for v in b.verts:
            q=[2*v.co[i]/g[i] for i in range(3)]
            for i in range(3): v.co[i]+=bauch*q[i]*max(0,1-q[(i+1)%3]**2)*max(0,1-q[(i+2)%3]**2)
    bmesh.ops.recalc_face_normals(b,faces=b.faces); return neu(name,b,m,True,uv,ort,dreh)
def oval(a,b,n=40,p=3.2): return [(a*abs(math.cos(w))**(2/p)*math.copysign(1,math.cos(w)),b*abs(math.sin(w))**(2/p)*math.copysign(1,math.sin(w))) for w in(2*pi*i/n for i in range(n))]
def rohr(name,pts,r,m,seg=8,uv=True):
    """Rohr entlang von Punkten; r Zahl oder Liste"""
    b=bmesh.new(); pts=[V(p) for p in pts]; R=r if isinstance(r,(list,tuple)) else [r]*len(pts); ri=[]; up=V((0,0,1))
    for i,p in enumerate(pts):
        t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); s=t.cross(up if abs(t.z)<.95 else V((1,0,0))).normalized(); u=s.cross(t)
        ri.append([b.verts.new(p+(s*math.cos(2*pi*k/seg)+u*math.sin(2*pi*k/seg))*R[i]) for k in range(seg)])
    for i in range(len(ri)-1):
        for k in range(seg): b.faces.new((ri[i][k],ri[i][(k+1)%seg],ri[i+1][(k+1)%seg],ri[i+1][k]))
    b.faces.new(ri[0][::-1]); b.faces.new(ri[-1]); bmesh.ops.recalc_face_normals(b,faces=b.faces); return neu(name,b,m,True,uv)
def masse(name,kugeln,m,voxel=.012,glatt=6,rauh=(),uv=True):
    """Weiche Koerper: Kugeln (x,y,z,rx,ry,rz) oder Kapseln (p1,p2,r1,r2) verschmelzen. rauh = [(Staerke,Groesse),..]"""
    b=bmesh.new()
    for k in kugeln:
        if len(k)==6: bmesh.ops.create_icosphere(b,subdivisions=4,radius=1,matrix=Matrix.Translation(k[:3])@Matrix.Diagonal((*k[3:],1)))
        else:
            p,q,r1,r2=V(k[0]),V(k[1]),k[2],k[3]; n=max(2,int((q-p).length/(min(r1,r2)*.35)))
            for i in range(n+1): f=i/n; bmesh.ops.create_icosphere(b,subdivisions=2,radius=r1+(r2-r1)*f,matrix=Matrix.Translation(p.lerp(q,f)))
    o=neu(name,b,m,True,False); mod(o,'REMESH',mode='VOXEL',voxel_size=voxel); mod(o,'SMOOTH',iterations=glatt,factor=.5); anwenden(o); me=o.data
    for s,g in rauh:
        no=[v.normal.copy() for v in me.vertices]
        for v,n in zip(me.vertices,no): v.co+=n*s*noise.fractal(v.co/g,1,2,3)
    me.update(); [setattr(p,'use_smooth',True) for p in me.polygons]; 
    if uv: wuerfeluv(o,KACHEL[m])
    return o
def kopie(o,ort,dreh=(0,0,0),s=1):
    k=o.copy(); bpy.context.scene.collection.objects.link(k); k.location=ort; k.rotation_euler=dreh; k.scale=(s,)*3 if isinstance(s,(int,float)) else s; return k
def verbinde(name,os_):
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT'); os_=[o for o in os_ if o]
    for o in os_:
        o.data=o.data.copy() if o.data.users>1 else o.data; o.select_set(True)
    bpy.context.view_layer.objects.active=os_[0]; bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name=name; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); return o
def licht(typ,ort,w,farbe,groesse=.3,ziel=None,winkel=45,weich=.4):
    l=bpy.data.lights.new('L',typ); l.energy=w; l.color=farbe; o=bpy.data.objects.new('L',l); bpy.context.scene.collection.objects.link(o); o.location=ort
    if typ=='AREA': l.size=groesse
    elif typ=='SUN': l.angle=groesse
    else: l.shadow_soft_size=groesse
    if typ=='SPOT': l.spot_size=math.radians(winkel); l.spot_blend=weich
    if ziel: o.rotation_euler=(V(ziel)-V(ort)).to_track_quat('-Z','Y').to_euler()
    return o
def nebel(dichte,farbe=(.7,.8,.8),mitte=(0,0,5),g=(60,60,14),aniso=.4):
    a=bpy.data.materials.new('nebel'); a.use_nodes=True; t=a.node_tree; t.nodes.clear(); v=t.nodes.new('ShaderNodeVolumeScatter'); v.inputs['Density'].default_value=dichte; v.inputs['Color'].default_value=(*farbe,1); v.inputs['Anisotropy'].default_value=aniso
    t.links.new(v.outputs[0],t.nodes.new('ShaderNodeOutputMaterial').inputs[1]); MAT['nebel']=a; KACHEL['nebel']=1; return kasten('Nebel',g,'nebel',mitte,f=0,uv=False)
def bild(name,pos,ziel,mm=22,samples=40,welt=(0,0,0),rollen=0,exp=0,g=(1280,720),fokus=None,blende=2.8):
    s=bpy.context.scene; cd=bpy.data.cameras.new('k'); c=bpy.data.objects.new('k',cd); s.collection.objects.link(c); s.camera=c; c.location=pos; cd.lens=mm; cd.clip_start=.02
    c.rotation_euler=((V(ziel)-V(pos)).to_track_quat('-Z','Y').to_matrix().to_4x4()@Matrix.Rotation(rollen,4,'Z')).to_euler()
    if fokus: cd.dof.use_dof=True; cd.dof.focus_distance=fokus; cd.dof.aperture_fstop=blende
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*welt,1)
    s.render.engine='CYCLES'; s.cycles.samples=samples; s.cycles.use_denoising=True; s.cycles.max_bounces=5; s.cycles.volume_bounces=0
    try: s.cycles.volume_biased=True; s.cycles.volume_max_steps=48; s.cycles.volume_step_rate=2
    except Exception as e: print('Volumen',e)
    s.cycles.use_adaptive_sampling=True; s.cycles.adaptive_threshold=.03; s.cycles.sample_clamp_indirect=3; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast'; s.view_settings.exposure=exp
    s.render.resolution_x,s.render.resolution_y=g; s.render.resolution_percentage=int(os.environ.get('PROZ','100')); s.render.image_settings.file_format='PNG'; s.render.filepath=f'{os.environ.get("ZIEL",H+"/../vorschau")}/{name}.png'; bpy.ops.render.render(write_still=True)
def dreiecke(): return sum(len(p.vertices)-2 for o in bpy.context.scene.objects if o.type=='MESH' for p in o.data.polygons)

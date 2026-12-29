"""Poly-Haven-Modelle (CC0) fuer die Map: verkleinern, Texturen als T_PH_<Name>_BC/_N/_ORM ablegen, Ursprung unten in der Mitte.
ph('id', ort, dreh, s) stellt eine Kopie auf. Rohdaten: ph_laden.py nach $PHM."""
from bau import *
import bau,json,numpy as np
from PIL import Image
PHM=os.environ.get('PHM','/tmp/phm'); CA=os.environ.get('CACHE','/tmp')
# Dreiecke nach dem Verkleinern, Texturgroesse
G={'old_bed_frame':(5000,512),'GothicBed_01':(6000,512),'vintage_radio_transceiver':(6000,1024),'portable_generator':(6000,1024),'korean_public_payphone_01':(6000,1024),'vintage_suitcase':(1600,1024),'rock_moss_set_01':(6000,1024),'namaqualand_boulder_02':(3500,1024),'namaqualand_boulder_04':(3500,1024),'boulder_01':(3500,1024),'dead_tree_trunk':(5000,1024),'tree_stump_01':(3500,1024),'fir_sapling':(9000,1024),'classic_laptop':(4000,1024),'wheelchair_01':(6000,512),'dry_branches_medium_01':(4000,512),'street_rat':(4000,512),'vintage_flashlight':(5000,1024),'metal_office_desk':(3000,1024),'wooden_bookshelf_worn':(3500,1024)}
VOR={}
def _tex(q,ziel,g,art):
    if os.path.exists(ziel): return
    m=Image.open(q).convert('RGB').resize((g,g),Image.LANCZOS)
    if art=='N': a=np.asarray(m).copy(); a[...,1]=255-a[...,1]; m=Image.fromarray(a)      # OpenGL -> DirectX
    m.save(ziel,quality=90,subsampling=0 if art!='BC' else 2)
def _material(i,k,m,js,g):
    """Ein glTF-Material in eins von meinen umwandeln"""
    n='PH_'+i+(f'_{k}' if k else '')
    if n in MAT: return n
    q=lambda t:f"{PHM}/{i}/"+js['images'][js['textures'][t['index']]['source']]['uri']; p=m.get('pbrMetallicRoughness',{})
    if 'baseColorTexture' not in p:
        z=H+'/ph_farben.json'; J=json.load(open(z)) if os.path.exists(z) else {}; J[n]=[p.get('baseColorFactor',[.5,.5,.5,1])[:3],p.get('roughnessFactor',.5),p.get('metallicFactor',0)]; json.dump(J,open(z,'w'),indent=0,sort_keys=True); f=p.get('baseColorFactor',[.5,.5,.5,1]); mat(n,None,tuple(f[:3]),r=p.get('roughnessFactor',.5),m=p.get('metallicFactor',0)); return n
    bc=q(p['baseColorTexture']); _tex(bc,f'{TEXD}/T_{n}_BC.jpg',g,'BC')
    if 'normalTexture' in m: _tex(q(m['normalTexture']),f'{TEXD}/T_{n}_N.jpg',g,'N')
    else: Image.new('RGB',(8,8),(128,128,255)).save(f'{TEXD}/T_{n}_N.jpg',quality=95)
    if 'metallicRoughnessTexture' in p: _tex(q(p['metallicRoughnessTexture']),f'{TEXD}/T_{n}_ORM.jpg',g,'ORM')
    else: Image.new('RGB',(8,8),(255,190,0)).save(f'{TEXD}/T_{n}_ORM.jpg',quality=95)
    mat(n,n); a=Image.open(bc)
    if m.get('alphaMode','OPAQUE')!='OPAQUE' and a.mode in('RGBA','LA','P'):
        z=f'{TEXD}/T_{n}_A.png'; a.convert('RGBA').split()[3].resize((g,g)).save(z); t=MAT[n].node_tree; im=t.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(z,check_existing=True); im.image.colorspace_settings.name='Non-Color'; t.links.new(im.outputs[0],t.nodes['Principled BSDF'].inputs['Alpha'])
    return n
def vorlage(i):
    if i in VOR and VOR[i].name in bpy.data.objects: return VOR[i]
    zi,g=G.get(i,(2500,512)); js=json.load(open(f'{PHM}/{i}/{i}.gltf')); namen={m['name']:_material(i,k,m,js,g) for k,m in enumerate(js.get('materials',[]))}; c=f'{CA}/ph_{i}.blend'
    if os.path.exists(c):
        with bpy.data.libraries.load(c) as (a,b): b.objects=a.objects
        o=b.objects[0]; bpy.context.scene.collection.objects.link(o)
    else:
        vor=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{PHM}/{i}/{i}.gltf'); L=[o for o in set(bpy.data.objects)-vor if o.type=='MESH']; L.sort(key=lambda o:o.name)
        for o in L: o.data=o.data.copy(); o.data.transform(o.matrix_world); o.parent=None; o.matrix_world=Matrix.Identity(4)
        for o in L:
            for q in o.data.uv_layers[1:][::-1]: o.data.uv_layers.remove(q)
            if o.data.uv_layers: o.data.uv_layers[0].name='UV'
        o=verbinde('SM_PH_'+i,L); [bpy.data.objects.remove(q) for q in set(bpy.data.objects)-vor-{o}]
        o.data.materials.update() if hasattr(o.data.materials,'update') else None
        n=sum(len(p.vertices)-2 for p in o.data.polygons)
        if n>zi*1.1:
            b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5); b.to_mesh(o.data); b.free(); m=o.modifiers.new('d','DECIMATE'); m.ratio=zi/n; anwenden(o)
        k=[V(v.co) for v in o.data.vertices]; mi=[min(q[a] for q in k) for a in range(3)]; ma=[max(q[a] for q in k) for a in range(3)]; o.data.transform(Matrix.Translation((-(mi[0]+ma[0])/2,-(mi[1]+ma[1])/2,-mi[2]))); bpy.data.libraries.write(c,{o})
    for k,m in enumerate(o.data.materials):
        n=m.name.rsplit('.',1)[0] if m.name[-4:-3]=='.' and m.name[-3:].isdigit() else m.name
        o.data.materials[k]=MAT[namen.get(m.name) or namen.get(n) or n.replace('MI_','')]
    for p in o.data.polygons: p.use_smooth=True
    o.rotation_mode='XYZ'; o.rotation_euler=(0,0,0); o.scale=(1,1,1); o.name='PHV_'+i; o.location=(0,0,-50); VOR[i]=o; return o
def ph(i,ort=(0,0,0),dreh=0,s=1,kipp=(0,0)):
    k=kopie(vorlage(i),ort,(kipp[0],kipp[1],dreh),s); k.name='PH_'+i; return k
def ph_teil(i,x=(-9,9),y=(-9,9),name=None,tris=None):
    """Schneidet aus einem Set ein Einzelstueck heraus (Mitte der Flaechen im Bereich x/y)"""
    v=vorlage(i); o=v.copy(); o.data=v.data.copy(); bpy.context.scene.collection.objects.link(o); b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[f for f in b.faces if not(x[0]<=f.calc_center_median().x<x[1] and y[0]<=f.calc_center_median().y<y[1])],context='FACES'); q=[w.co for w in b.verts]; mi=[min(w[a] for w in q) for a in range(3)]; ma=[max(w[a] for w in q) for a in range(3)]
    for w in b.verts: w.co-=V(((mi[0]+ma[0])/2,(mi[1]+ma[1])/2,mi[2]))
    b.to_mesh(o.data); b.free()
    if tris: n=sum(len(p.vertices)-2 for p in o.data.polygons); mod(o,'DECIMATE',ratio=min(1,tris/n)); anwenden(o)
    o.name=name or 'PH_'+i; o.location=(0,0,-50); return o
def masse_ph(i): o=vorlage(i); return tuple(round(max(v.co[a] for v in o.data.vertices)-min(v.co[a] for v in o.data.vertices),2) for a in range(3))
if __name__=='__main__':
    from ph_laden import IDS
    L=[i for i in IDS if os.path.exists(f'{PHM}/{i}/{i}.gltf')][int(sys.argv[1])::int(sys.argv[2])]
    for k,i in enumerate(L):
        m=masse_ph(i); g=1.0/max(m); ph(i,((k%7)*1.35,-(k//7)*1.35,0),0,g); o=VOR[i]; print('MODELL',i,m,sum(len(p.vertices)-2 for p in o.data.polygons),[a.name for a in o.data.materials],flush=True)
        q=schrift_(i,((k%7)*1.35,-(k//7)*1.35-.62,.02)) if 'schrift_' in globals() else None
    licht('SUN',(0,0,9),3,(1,1,1),.2,(-3,4,0)); bild('modelle_'+sys.argv[1],(4.05,-9.5,8.5),(4.05,-2.6,0),40,8,(.35,.35,.38),g=(1500,1000)); print('REIHENFOLGE',L)

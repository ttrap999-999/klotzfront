import struct,json,io,numpy as np
from PIL import Image
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def quat(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def lade(pfad):
    b=open(pfad,'rb').read(); cl=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+cl]); body=b[20+cl:]
    def acc(k):
        a=j['accessors'][k]; bv=j['bufferViews'][a['bufferView']]; o=bv.get('byteOffset',0)+a.get('byteOffset',0); t=CT[a['componentType']]; n=NC[a['type']]; s=a.get('byteStride') or 0; e=np.dtype(t).itemsize*n; s=s or e
        idx=np.arange(a['count'])[:,None]*s+np.arange(e)[None]
        return np.frombuffer(np.frombuffer(body,np.uint8,offset=o)[idx].tobytes(),t).reshape(a['count'],n)
    bilder={}
    for k,i in j.get('images',{}).items():
        x=(i.get('extensions') or {}).get('KHR_binary_glTF')
        if x: bv=j['bufferViews'][x['bufferView']]; d=body[bv.get('byteOffset',0):][:bv['byteLength']]
        else:
            import base64; d=base64.b64decode(i['uri'].split(',',1)[1])
        bilder[k]=Image.open(io.BytesIO(d)); bilder[k].load()
    def mat(m):
        x=j['materials'][m]; v=dict(x.get('values') or {})
        for e in (x.get('extensions') or {}).values(): v.update(e.get('values',{}))
        d=v.get('diffuse',v.get('tex',[.8,.8,.8,1])); im=None; f=[1,1,1,1]
        if isinstance(d,str): im=j['textures'][d]['source']
        elif isinstance(d,list) and d and isinstance(d[0],str): im=j['textures'][d[0]]['source']
        else: f=list(d)+[1]*(4-len(d))
        tr=v.get('transparency',1); tr=tr[0] if isinstance(tr,list) else tr
        return dict(bild=im,farbe=[float(q) for q in f[:4]],alpha=float(tr)*(f[3] if im is None else 1),glanz=v.get('shininess'),stoff=x.get('name',m))
    teile=[]
    def geh(k,M,kette):
        n=j['nodes'][k]; m=np.eye(4)
        if 'matrix' in n: m=np.array(n['matrix'],float).reshape(4,4).T
        else:
            if 'rotation' in n: m[:3,:3]=quat(n['rotation'])
            if 'scale' in n: m[:3,:3]=m[:3,:3]*np.array(n['scale'])
            if 'translation' in n: m[:3,3]=n['translation']
        M=M@m; kette=kette+[n.get('name') or k]
        for g in n.get('meshes',[]):
            me=j['meshes'][g]
            for i,p in enumerate(me['primitives']):
                if p.get('mode',4)!=4: continue
                a=p['attributes']; V=acc(a['POSITION']).astype(float); V=(V@M[:3,:3].T)+M[:3,3]
                N=acc(a['NORMAL']).astype(float)@np.linalg.inv(M[:3,:3]) if 'NORMAL' in a else np.zeros_like(V)
                N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
                uv=[x for x in a if x.startswith('TEXCOORD')]; U=acc(a[uv[0]]).astype(float) if uv else np.zeros((len(V),2))
                T=acc(p['indices']).astype(int).reshape(-1,3) if 'indices' in p else np.arange(len(V)).reshape(-1,3)
                if np.linalg.det(M[:3,:3])<0: T=T[:,::-1]
                teile.append(dict(name='/'.join(map(str,kette[1:])) or 'root',mesh=me.get('name',g),i=i,V=V,N=N,U=U,T=T,**mat(p['material'])))
        for c in n.get('children',[]): geh(c,M,kette)
    for s in j['scenes'][j.get('scene',list(j['scenes'])[0])]['nodes']: geh(s,np.eye(4),[])
    return teile,bilder

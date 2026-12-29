"""Laedt CC0-Materialien von Poly Haven (1K) und macht daraus UEFN-Texturen:
T_<Name>_BC (Farbe), T_<Name>_N (Normale, DirectX), T_<Name>_ORM (AO, Rauheit, Metall)."""
import os,sys,subprocess,numpy as np
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
H=os.path.dirname(os.path.abspath(__file__)); AUS=H+'/../assets/Texturen'; ZW=os.environ.get('PH','/tmp/ph'); os.makedirs(ZW,exist_ok=True)
URL='https://huggingface.co/datasets/hanshuo123i/polyhaven-textures-1k/resolve/main'
# Name: (Quelle, Toenung, Saettigung, Kontrast)
T={'Sitz':('denim_fabric',(.55,.62,.85),.9,1),'Teppich':('dirty_carpet',(.45,.5,.62),.5,1.1),'Fels':('rock_face_03',(.8,.86,.84),.6,1.1),'Klippe':('cliff_side',(.75,.8,.8),.5,1.1),
 'Rinde':('pine_bark',(.7,.7,.72),.6,1),'Waldboden':('forrest_ground_01',(.7,.72,.75),.6,1),'Brand':('burned_ground_01',(.8,.8,.8),.6,1.1),'Matsch':('brown_mud_leaves_01',(.6,.62,.65),.6,1),
 'Rost':('rusty_metal_04',(.75,.72,.7),.8,1.1),'Blech':('metal_plate',(.8,.84,.88),.5,1),'Beton':('concrete_wall_007',(.7,.76,.74),.5,1.1),'Betonboden':('concrete_floor_worn_001',(.6,.64,.62),.5,1.1),
 'Bretter':('weathered_planks',(.75,.73,.7),.6,1.1),'Fleece':('knitted_fleece',(.95,.88,.78),.35,1),'Haut':('leather_white',(.62,.62,.54),.5,1.4),'Putz':('worn_mossy_plasterwall',(.7,.76,.7),.6,1.1)}
def hol(a):
    q,art,e=a; z=f'{ZW}/{q}_{art}.{e}'
    if not os.path.exists(z): subprocess.run(['curl','-sfL','--retry','3','-o',z,f'{URL}/{q}/{q}_{art}_1k.{e}'],check=False)
    return z if os.path.exists(z) else None
def mach(n):
    q,ton,sat,kon=T[n]; f=lambda a,m='RGB':np.asarray(Image.open(a).convert(m).resize((1024,1024)),float)/255
    bc=hol((q,'diff','jpg')) or hol((q,'col_01','jpg')) or hol((q,'col_1','jpg')); no=hol((q,'nor_gl','jpg')); arm=hol((q,'arm','jpg'))
    if not bc or not no: return f'{n}: FEHLT {q} bc={bc} n={no}'
    c=f(bc); g=c.mean(-1,keepdims=True); c=g+(c-g)*sat; c=np.clip((c*ton-.4)*kon+.4,0,1); Image.fromarray((c*255).astype('uint8')).save(f'{AUS}/T_{n}_BC.jpg',quality=90)
    m=f(no); m[...,1]=1-m[...,1]; Image.fromarray((m*255).astype('uint8')).save(f'{AUS}/T_{n}_N.jpg',quality=93,subsampling=0)
    o=f(arm) if arm else np.ones((1024,1024,3))*(1,.8,0); Image.fromarray((o*255).astype('uint8')).save(f'{AUS}/T_{n}_ORM.jpg',quality=90,subsampling=0); return f'{n}: ok {"" if arm else "ohne ARM"}'
if __name__=='__main__':
    with ThreadPoolExecutor(8) as p: print('\n'.join(p.map(mach,[a for a in T if not sys.argv[1:] or a in sys.argv[1:]])))

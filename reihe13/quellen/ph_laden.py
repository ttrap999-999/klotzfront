"""Laedt CC0-Modelle von Poly Haven (glTF, 1K) nach $PHM. Aufruf: ph_laden.py [id ...]"""
import json,os,sys,subprocess
from concurrent.futures import ThreadPoolExecutor
Z=os.environ.get('PHM','/tmp/phm'); os.makedirs(Z,exist_ok=True)
IDS='''vintage_flashlight classic_laptop vintage_radio_transceiver portable_generator metal_jerrycan old_bed_frame GothicBed_01 painted_wooden_cabinet painted_wooden_cabinet_02 painted_wooden_nightstand painted_wooden_chair_01 barrel_stove Lantern_01 wooden_bookshelf_worn hanging_picture_frame_01 wooden_crate_01 wooden_axe bull_head metal_office_desk Television_01 korean_public_payphone_01 wheelchair_01 medical_box strawberry_chocolate_cake portable_cassette_player binder_notebook rubber_duck_toy WetFloorSign_01 old_gas_mask SchoolChair_01 standing_chalkboard_01 street_rat security_camera_01 korean_fire_extinguisher_01 trashbag cardboard_box_01 vintage_suitcase hand_truck picke_dirty_01 barrel_03 rusted_spade_01 rock_moss_set_01 namaqualand_boulder_04 tree_stump_01 dead_tree_trunk dry_branches_medium_01 fern_02 clipboard vintage_grandfather_clock_01 '''.split()
def hol(u,p):
    os.makedirs(os.path.dirname(p),exist_ok=True)
    if not os.path.exists(p): subprocess.run(['curl','-sfL','--retry','3','-m','600','-A','asset-fetch-script','-o',p+'.t',u],check=True); os.rename(p+'.t',p)
def modell(i):
    hol(f'https://api.polyhaven.com/files/{i}',f'{Z}/{i}/files.json'); d=json.load(open(f'{Z}/{i}/files.json'))['gltf']['1k']['gltf']; g=d['size']+sum(x['size'] for x in d['include'].values())
    if g>float(os.environ.get('MAXMB','60'))*1e6: return f'{i}: {g/1e6:.0f} MB, uebersprungen'
    hol(d['url'],f'{Z}/{i}/{i}.gltf')
    for p,x in d['include'].items():
        q=os.path.normpath(p); assert not q.startswith(('..','/')); hol(x['url'],f'{Z}/{i}/{q}')
    return f'{i}: {g/1e6:.1f} MB'
if __name__=='__main__':
    with ThreadPoolExecutor(6) as p: print('\n'.join(p.map(modell,sys.argv[1:] or IDS)))

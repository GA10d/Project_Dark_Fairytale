"""Blender 5.2 entry point. Build individual GLBs or all, then re-import them."""
from pathlib import Path
import sys
base=Path(__file__).resolve().parent
sys.path.insert(0,str(base))
import rig_base as rb
from rig_base import *
from rooms import scenery
from objects import names, object_for
rooms=['nursery','bath','orbit']
store=base.parent/'overlay'
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(MODELS)+rooms+names
built={}
for name in args:
    clean()
    PARTS.clear()
    random.seed(313)
    room=name in rooms
    if name in names:
        object_for(name)
        REQUIRED[name]=['StillLife']
    elif room:
        scenery(rooms.index(name))
        REQUIRED[name]=['North','West','South','East']
    else:
        from couture import dress
        MODELS[name]()
        dress(name)
    rb.OUT_DIR=str(store/('night' if room or name in names else 'assets/models'))
    Path(rb.OUT_DIR).mkdir(exist_ok=True,parents=True)
    root,objs,tris,pivots,parents=build(name)
    export(name,root)
    built[name]=dict(pivots=pivots,parents=parents,triangles=tris)
    if verify([name],built)[0][1]!='OK':raise ValueError(name)
    print('REIMPORT',name,tris,flush=True)
if len(args)==len(MODELS)+len(rooms)+len(names):
    (base.parent/'preview'/'pivots.json').write_text(json.dumps(built,indent=2),'utf8')


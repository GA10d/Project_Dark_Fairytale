"""Build the house scenery and props of houses.py with the same pipeline as build.py.

Runs with the bpy module: python build_houses.py [names]. Writes Art/overlay/night/<name>.glb, re-imports each to
check it, then copies the GLB into Game/godot/night (the stage and props.gd read it from there)."""
from pathlib import Path
import sys, shutil, random
base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
import rig_base as rb
from rig_base import clean, build, export, verify, PARTS, REQUIRED, Part
import houses

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
names = argv or list(houses.ROOMS) + list(houses.PROPS)
store = base.parent / 'overlay' / 'night'
game = base.parent.parent / 'Game' / 'godot' / 'night'
store.mkdir(parents=True, exist_ok=True)
rb.OUT_DIR = str(store)
built = {}
for name in names:
    clean()
    PARTS.clear()
    random.seed(313)
    if name in houses.ROOMS:
        houses.ROOMS[name]()
        REQUIRED[name] = ['North', 'West', 'South', 'East']
    else:
        houses.PROPS[name](Part('StillLife', jit=.0015))
        REQUIRED[name] = ['StillLife']
    root, objs, tris, pivots, parents = build(name)
    export(name, root)
    built[name] = dict(pivots=pivots, parents=parents, triangles=tris)
    if verify([name], built)[0][1] != 'OK':
        raise ValueError(name)
    shutil.copyfile(store / (name + '.glb'), game / (name + '.glb'))
    print('BUILT', name, tris, flush=True)

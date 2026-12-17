"""Build the second batch of heroes (heroes2.py: frost01, wax01) with the same pipeline as build.py.

Runs either inside Blender (-P build_heroes2.py -- names) or with the bpy module (python build_heroes2.py names).
Writes Art/overlay/assets/models/<name>.glb, re-imports each to check parts and pivots, then copies the
GLB into Game/godot/assets/models (the game reads it from there).

NOTE (2026-12-17): the shipped GLBs of the 8 new monsters (frost01 wax01 grass01 wind01 train01 bubble01
tooth01 doll01) are the owner-supplied remakes, not this script's output. Running it overwrites them.
Their node names, parents and pivots match PARTS here, so animations keep working."""
from pathlib import Path
import sys, shutil, random
base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
import rig_base as rb
from rig_base import clean, build, export, verify, PARTS
import heroes2

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
names = argv or list(heroes2.HEROES2)
store = base.parent / 'overlay' / 'assets' / 'models'
game = base.parent.parent / 'Game' / 'godot' / 'assets' / 'models'
store.mkdir(parents=True, exist_ok=True)
rb.OUT_DIR = str(store)
built = {}
for name in names:
    clean()
    PARTS.clear()
    random.seed(313)
    rb.MODELS[name]()
    root, objs, tris, pivots, parents = build(name)
    export(name, root)
    built[name] = dict(pivots=pivots, parents=parents, triangles=tris)
    if verify([name], built)[0][1] != 'OK':
        raise ValueError(name)
    shutil.copyfile(store / (name + '.glb'), game / (name + '.glb'))
    print('BUILT', name, tris, flush=True)

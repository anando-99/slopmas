"""Builds every part model. blender -b -P tools/models/gifts.py -- <out dir> [part ids...]"""
import sys, os, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import lib
from old_parts import MODELS as OLD
try:
	from new_parts import MODELS as NEW
except ImportError:
	NEW = {}

args = sys.argv[sys.argv.index('--') + 1:]
out = args[0]
want = args[1:]
os.makedirs(out, exist_ok=True)
models = dict(OLD)
models.update(NEW)
from gun_parts import MODELS as GUNS
models.update(GUNS)
for pid, fn in models.items():
	if want and pid not in want:
		continue
	lib.reset()
	try:
		objs = fn()
		tris = sum(len(o.data.polygons) for o in objs)
		lib.export(objs, os.path.join(out, pid + '.glb'))
		print('built', pid, len(objs), 'objects', tris, 'faces')
	except Exception:
		print('FAILED', pid)
		traceback.print_exc()

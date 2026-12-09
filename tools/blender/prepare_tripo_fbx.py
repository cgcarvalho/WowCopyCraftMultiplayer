"""Convert an authorized local Tripo FBX into an unmodified PBR GLB master.

Preserves world geometry, UVs and texture resolution. Rigging is a separate step.
"""
import argparse
import json
import sys
from pathlib import Path
import bpy
from mathutils import Matrix

parser=argparse.ArgumentParser()
parser.add_argument('--source',required=True)
parser.add_argument('--output',required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
source=Path(args.source).resolve()
output=Path(args.output).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
if source.suffix.lower()=='.fbx':bpy.ops.import_scene.fbx(filepath=str(source))
else:bpy.ops.import_scene.gltf(filepath=str(source))
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
for obj in meshes:
    world=obj.matrix_world.copy();obj.parent=None;obj.matrix_world=Matrix.Identity(4)
    obj.data.transform(world);obj.data.update()
for obj in list(bpy.context.scene.objects):
    if obj not in meshes:bpy.data.objects.remove(obj,do_unlink=True)
report={'file':source.name,'meshes':[],'images':[]}
for obj in meshes:
    points=[v.co for v in obj.data.vertices]
    report['meshes'].append({'name':obj.name,'vertices':len(points),'triangles':sum(len(f.vertices)-2 for f in obj.data.polygons),
        'min':[min(p[i] for p in points) for i in range(3)],'max':[max(p[i] for p in points) for i in range(3)],
        'materials':[m.name for m in obj.data.materials]})
for im in bpy.data.images:
    if im.type=='IMAGE':report['images'].append({'name':im.name,'size':list(im.size)})
output.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',use_selection=True,export_animations=False,export_skins=False,export_cameras=False,export_lights=False)
output.with_suffix('.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print('LULU_MASTER_READY',source.name)

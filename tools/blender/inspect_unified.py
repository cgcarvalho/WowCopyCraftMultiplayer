"""Render orthographic source views and report mesh bounds, without editing inputs."""
import argparse, json, sys
from pathlib import Path
import bpy
from mathutils import Vector

p = argparse.ArgumentParser()
p.add_argument('--source', required=True)
p.add_argument('--output', required=True)
a = p.parse_args(sys.argv[sys.argv.index('--') + 1:])
out = Path(a.output).resolve(); out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path(a.source).resolve()))
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
points = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
lo = Vector(tuple(min(v[i] for v in points) for i in range(3)))
hi = Vector(tuple(max(v[i] for v in points) for i in range(3)))
center = (lo + hi) / 2; size = max(hi-lo)
report = {'bounds': [list(lo), list(hi)], 'meshes': [{'name': o.name, 'vertices': len(o.data.vertices), 'faces': len(o.data.polygons)} for o in meshes]}
(out/'geometry.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
print('SOURCE_GEOMETRY', json.dumps(report))
scene = bpy.context.scene
scene.render.engine = 'CYCLES'; scene.cycles.samples = 12
scene.render.resolution_x = 600; scene.render.resolution_y = 720; scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new('Studio'); scene.world.use_nodes = True
scene.world.node_tree.nodes['Background'].inputs[0].default_value = (.18,.20,.24,1)
scene.world.node_tree.nodes['Background'].inputs[1].default_value = .6
scene.view_settings.view_transform = 'Standard'
bpy.ops.object.camera_add(); camera = bpy.context.object; scene.camera = camera
camera.data.type='ORTHO'; camera.data.ortho_scale=size*1.22
for direction in [(1,-1,2),(-1,-1,1),(0,1,1)]:
    bpy.ops.object.light_add(type='AREA', location=center+Vector(direction)*size*2)
    lamp=bpy.context.object; lamp.data.energy=400*size*size; lamp.data.shape='DISK'; lamp.data.size=size*3
    lamp.rotation_euler=(center-lamp.location).to_track_quat('-Z','Y').to_euler()
for name, direction in [('plusX',(1,0,0)),('minusX',(-1,0,0)),('plusY',(0,1,0)),('minusY',(0,-1,0))]:
    camera.location=center+Vector(direction)*size*3+Vector((0,0,size*.10))
    camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(name+'.png')); bpy.ops.render.render(write_still=True)

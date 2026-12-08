"""Render and measure a decoded Tripo master before changing runtime assets."""
import argparse
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_unified_roster import normalize


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--height', type=float, default=1.02)
    parser.add_argument('--stats-only', action='store_true')
    parser.add_argument('--runtime', action='store_true')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    directory = Path(args.output).resolve()
    directory.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(args.source).resolve()))
    helpers = {bone.custom_shape for armature in bpy.context.scene.objects
               if armature.type == 'ARMATURE' for bone in armature.pose.bones if bone.custom_shape}
    for helper in helpers:
        bpy.data.objects.remove(helper, do_unlink=True)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    normalize(meshes, args.height)
    if args.runtime:
        for mesh in meshes:
            mesh.modifiers.clear()
            mesh.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'Z'))
    report = {'source': Path(args.source).name, 'meshes': []}
    for mesh in meshes:
        points = [v.co for v in mesh.data.vertices]
        shader = next((n for n in mesh.data.materials[0].node_tree.nodes
                       if n.type == 'BSDF_PRINCIPLED'), None)
        image = shader.inputs['Base Color'].links[0].from_node.image if shader and shader.inputs['Base Color'].is_linked else None
        mean_color = None
        if image:
            pixels = np.empty(len(image.pixels), dtype=np.float32)
            image.pixels.foreach_get(pixels)
            mean_color = pixels.reshape(-1, 4)[:, :3].mean(axis=0).tolist()
        report['meshes'].append({
            'name': mesh.name, 'vertices': len(points),
            'triangles': sum(len(p.vertices) - 2 for p in mesh.data.polygons),
            'minimum': [min(p[i] for p in points) for i in range(3)],
            'maximum': [max(p[i] for p in points) for i in range(3)],
            'materials': [m.name for m in mesh.data.materials if m],
            'mean_color': mean_color,
        })
    report['textures'] = [{'name': im.name, 'size': list(im.size)}
                          for im in bpy.data.images if im.type == 'IMAGE']
    (directory / 'geometry.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    if args.stats_only:
        print('MASTER_MEASURED', len(meshes), 'meshes')
        return
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 24
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('InspectionWorld')
    scene.world.color = (.16, .16, .16)
    scene.view_settings.view_transform = 'AgX'
    for name, position, energy, size in [
        ('Key', (-2, -3, 4), 350, 4),
        ('Fill', (3, -1, 2), 200, 3),
        ('Rim', (1, 3, 3), 300, 2),
    ]:
        bpy.ops.object.light_add(type='AREA', location=Vector(position) * args.height)
        light = bpy.context.object
        light.name = name
        light.data.energy = energy * args.height ** 2
        light.data.shape = 'DISK'
        light.data.size = size * args.height
        light.rotation_euler = (Vector((0, 0, args.height * .5)) - light.location).to_track_quat('-Z', 'Y').to_euler()
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = args.height * 1.3
    scene.camera = camera
    target = Vector((0, 0, args.height * .5))
    for name, direction in [('front', (0, -3, .1)), ('three-quarter', (2, -3, .2)),
                            ('side', (3, 0, .1)), ('back', (0, 3, .1))]:
        camera.location = target + Vector(direction) * args.height
        camera.rotation_euler = (target - camera.location).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = str(directory / (name + '.png'))
        bpy.ops.render.render(write_still=True)
    print('MASTER_INSPECTED', json.dumps(report))


if __name__ == '__main__':
    main()

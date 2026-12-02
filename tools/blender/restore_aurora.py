"""Rig the user's original Aurora mesh using the current gameplay animation set.

Run with Blender 5.3. The archived original is read only; the exported hero keeps
the current 1.18 m gameplay scale and all locomotion, spell and socket names.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from combat_animations import author


HEIGHT = 1.18
PROFILE = dict(height=HEIGHT, hip=.29, shoulder=.445, neck=.50,
               right=(-.255, -.125, .385), left=(.22, -.115, .385),
               right_elbow=(-.19, -.035, .405), left_elbow=(.18, -.035, .405))


def colors(mesh):
    shader = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    image = shader.inputs['Base Color'].links[0].from_node.image
    pixels = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(image.size[1], image.size[0], 4)
    result = np.zeros((len(mesh.data.vertices), 3))
    uv = mesh.data.uv_layers.active.data
    for loop in mesh.data.loops:
        u, v = uv[loop.index].uv
        result[loop.vertex_index] = pixels[int(v * image.size[1]) % image.size[1], int(u * image.size[0]) % image.size[0], :3]
    return result


def equipment(mesh):
    painted = colors(mesh)
    staff_faces = []
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices) / HEIGHT
        color = painted[list(face.vertices)].mean(axis=0)
        x, y, z = p
        brown = color[0] > color[1] * 1.15 and color[0] > color[2] * 1.1
        magenta = color[2] > color[1] * 1.8 and color[0] > color[1] * 1.5
        pole = z < .44 and roster.distance(p, Vector((-.18, -.025, .02)), Vector((-.263, -.076, .43))) < .028
        crown = x < -.205 and y < -.025 and .43 < z < .625 and (brown or magenta or min(color) > .6)
        if pole or crown:
            staff_faces.append(face.index)
    staff = roster.separate_faces(mesh, staff_faces, 'Aurora_Staff')
    # Face indices changed after separation, so select the shield on the remaining body.
    shield_faces = []
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices) / HEIGHT
        x, y, z = p
        inside = ((x - .218) / .12) ** 2 + ((z - .38) / .15) ** 2 < 1
        if inside and y < -.075:
            shield_faces.append(face.index)
    shield = roster.separate_faces(mesh, shield_faces, 'Aurora_Shield')
    return [staff, shield]


def bind(mesh, rig):
    painted = colors(mesh)
    for bone in rig.data.bones:
        mesh.vertex_groups.new(name=bone.name)
    prop = {'Aurora_Staff': 'RightHand', 'Aurora_Shield': 'LeftHand'}.get(mesh.name)
    for vertex in mesh.data.vertices:
        p = vertex.co / HEIGHT
        x, y, z = p
        side = 'Left' if x > 0 else 'Right'
        brown = painted[vertex.index, 0] > painted[vertex.index, 2] * 1.1
        if prop:
            weights = [(prop, 1)]
        elif z > .475 or (z > .43 and brown and abs(x) < .245 and (abs(x) > .075 or y > .02)):
            weights = [('Head', 1)]
        elif z < .115:
            weights = [(side + 'Foot', 1)]
        elif z < .26:
            keys = [side + 'UpLeg', side + 'Leg', side + 'Foot']
            weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local, rig.data.bones[key].tail_local) + HEIGHT * .025) ** 5) for key in keys]
            total = sum(weight for _, weight in weights)
            # A continuous transition keeps the flared coat and belt together.
            # Color thresholds here would create visible seams between triangles.
            def smooth(low, high, value):
                t = max(0, min(1, (value - low) / (high - low)))
                return t * t * (3 - 2 * t)
            hip_blend = smooth(.16, .26, z)
            front_coat = smooth(.025, .065, -y) * smooth(.17, .22, z)
            outer_coat = smooth(.11, .17, abs(x)) * smooth(.18, .23, z)
            hip_blend = max(hip_blend, front_coat, outer_coat)
            weights = [(key, weight / total * (1 - hip_blend)) for key, weight in weights]
            weights.append(('Hips', hip_blend))
        elif abs(x) > .145 and z < .48 and (z > .335 or abs(x) > .195):
            keys = [side + 'Arm', side + 'ForeArm', side + 'Hand']
            weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local, rig.data.bones[key].tail_local) + HEIGHT * .025) ** 5) for key in keys]
        else:
            keys = ['Hips', 'Spine', 'Spine2']
            weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local, rig.data.bones[key].tail_local) + HEIGHT * .03) ** 4) for key in keys]
        total = sum(weight for _, weight in weights)
        for key, weight in weights:
            mesh.vertex_groups[key].add([vertex.index], weight / total, 'REPLACE')
    modifier = mesh.modifiers.new('Original Aurora humanoid skin', 'ARMATURE')
    modifier.object = rig
    mesh.parent = rig
    mesh.matrix_parent_inverse = rig.matrix_world.inverted()


def weld_weights(meshes):
    """Keep UV duplicates and separated prop seams coincident in every pose."""
    shared = {}
    props = {'Aurora_Staff': 'RightHand', 'Aurora_Shield': 'LeftHand'}
    for mesh in meshes:
        for vertex in mesh.data.vertices:
            key = tuple(round(float(value), 6) for value in vertex.co)
            shared.setdefault(key, []).append((mesh, vertex.index))
    seams = 0
    for entries in shared.values():
        if len(entries) < 2:
            continue
        seams += 1
        prop = next((props[mesh.name] for mesh, _ in entries if mesh.name in props), None)
        weights = {}
        if prop:
            weights[prop] = 1
        else:
            for mesh, index in entries:
                for group in mesh.data.vertices[index].groups:
                    key = mesh.vertex_groups[group.group].name
                    weights[key] = weights.get(key, 0) + group.weight
        total = sum(weights.values())
        for mesh, index in entries:
            for group in mesh.vertex_groups:
                group.remove([index])
            for key, weight in weights.items():
                if weight > 1e-8:
                    mesh.vertex_groups[key].add([index], weight / total, 'REPLACE')
    return seams


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--archive', required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    source = Path(args.source).resolve()
    output = Path(args.output).resolve()
    archive = Path(args.archive).resolve()
    archive.mkdir(parents=True, exist_ok=True)
    original_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if len(meshes) != 1:
        raise RuntimeError('Expected the single original textured Aurora mesh')
    points = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    # This Blender export already faces authoring -Y, unlike raw Tripo meshes.
    transform = Matrix.Scale(HEIGHT / (hi.z - lo.z), 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    for mesh in meshes:
        world = mesh.matrix_world.copy()
        mesh.parent = None
        mesh.matrix_world = Matrix.Identity(4)
        mesh.data.transform(transform @ world)
        mesh.data.update()
    meshes[0].name = 'Aurora_OriginalBody'
    meshes += equipment(meshes[0])
    roster.SOCKETS['Aurora'] = [(-.29, -.13, .55), (.218, -.13, .375)]
    rig = roster.skeleton('Aurora', PROFILE)
    for mesh in meshes:
        bind(mesh, rig)
    seams = weld_weights(meshes)
    clips = author(rig, 'Aurora', HEIGHT)
    root = bpy.data.objects.new('Aurora', None)
    bpy.context.collection.objects.link(root)
    rig.parent = root
    root.rotation_euler.z = math.pi
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(archive / 'Aurora-animado.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root, rig, *meshes]:
        obj.select_set(True)
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True,
                             export_animations=True, export_animation_mode='NLA_TRACKS', export_nla_strips=True,
                             export_skins=True, export_force_sampling=True, export_frame_range=False,
                             export_cameras=False, export_lights=False)
    report = {'hero': 'Aurora', 'source': source.name, 'source_sha256': original_hash,
              'original_height': float(hi.z - lo.z), 'runtime_height': HEIGHT,
              'original_triangles': 29410, 'runtime_triangles': sum(len(o.data.polygons) for o in meshes),
              'bones': len(rig.data.bones), 'clips': clips,
              'continuous_skin_seams': seams,
              'materials': 'Original PBR textures and material values, unchanged',
              'appearance': 'User original: lilac hat, brown hair, heart shield',
              'animation': 'Current combat_animations.py and locomotion.py, adapted humanoid proportions'}
    if hashlib.sha256(source.read_bytes()).hexdigest() != original_hash:
        raise RuntimeError('Read-only original unexpectedly changed')
    (archive / 'provenance.json').write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf-8')
    print('RESTORED_AURORA_OK', json.dumps(report, ensure_ascii=False))


if __name__ == '__main__':
    main()

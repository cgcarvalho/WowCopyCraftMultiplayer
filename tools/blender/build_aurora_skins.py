"""Bind approved Aurora costumes to the game's spell/locomotion skeleton.

The original hero and read-only Tripo sources are never overwritten. Decode
Meshopt input with glTF Transform before running this Blender 5.3 script.
"""
import argparse
import hashlib
import json
import math
import sys
from collections import deque
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from combat_animations import author
from restore_aurora import colors, equipment as base_equipment, weld_weights


PROFILES = {
    'scarlet': dict(height=1.02, hip=.35, shoulder=.57, neck=.64,
                    right=(-.245, -.14, .485), left=(.235, -.12, .46)),
    'eclipse': dict(height=1.02, hip=.37, shoulder=.60, neck=.665,
                    right=(-.235, -.15, .49), left=(.22, -.13, .46)),
    'explorer': dict(height=1.02, hip=.36, shoulder=.59, neck=.66,
                    right=(-.24, -.15, .495), left=(.235, -.12, .46)),
    'snow': dict(height=1.02, hip=.34, shoulder=.57, neck=.64,
                    right=(-.26, -.15, .475), left=(.235, -.14, .45)),
    'twilight': dict(height=1.02, hip=.36, shoulder=.59, neck=.66,
                    right=(-.24, -.15, .495), left=(.235, -.13, .455)),
}

BASE_FACE_SCALE = .90
BASE_FACE_ORIGIN = Vector((0, -.06, .70))
SKIN_FACE_ORIGIN = Vector((0, -.138, .78))


def delete_faces(mesh, indices):
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in indices], context='FACES')
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.data.update()


def hair_region(mesh):
    """Follow connected brown hair from the crown/sides, not dark eye pixels."""
    painted = colors(mesh)
    candidates = set()
    seeds = set()
    neighbors = {}
    keys = [tuple(round(float(c), 5) for c in vertex.co) for vertex in mesh.data.vertices]
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
        r, g, b = painted[list(face.vertices)].mean(axis=0)
        if p.z > .66 and r > g * 1.15 and g > b * 1.10 and g < .30:
            candidates.add(face.index)
            if p.z > .89 or (abs(p.x) > .16 and p.z > .72) or (p.y > .03 and p.z > .70):
                seeds.add(face.index)
            for index in face.vertices:
                neighbors.setdefault(keys[index], []).append(face.index)
    region = set(seeds)
    pending = deque(seeds)
    while pending:
        face = mesh.data.polygons[pending.popleft()]
        for index in face.vertices:
            for other in neighbors.get(keys[index], []):
                if other not in region:
                    region.add(other)
                    pending.append(other)
    return region


def remove_generated_face(mesh):
    """Remove the generated facial features, preserving hair and clothing."""
    remove = []
    hair = hair_region(mesh)
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
        x, y, z = p
        if (x / .12) ** 2 + ((z - .78) / .08) ** 2 < 1 and y < -.055 and face.index not in hair:
            remove.append(face.index)
    delete_faces(mesh, remove)
    return len(remove)


def import_original_face(source):
    """Copy the base facial surface and its original UVs and texture."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported = set(bpy.context.scene.objects) - before
    mesh = next(o for o in imported if o.type == 'MESH')
    points = [mesh.matrix_world @ v.co for v in mesh.data.vertices]
    lo = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    hi = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    transform = Matrix.Scale(1.18 / (hi.z - lo.z), 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    world = mesh.matrix_world.copy()
    mesh.parent = None
    mesh.matrix_world = Matrix.Identity(4)
    mesh.data.transform(transform @ world)
    for gear in base_equipment(mesh):
        bpy.data.objects.remove(gear, do_unlink=True)
    painted = colors(mesh)
    old_hair = hair_region(mesh)
    remove = []
    for face in mesh.data.polygons:
        x, y, z = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
        # The clothing, hat and back of the head belong to each costume.
        # Eyes, brows, nose, cheeks, mouth and chin come from the base model.
        r, g, b = painted[list(face.vertices)].mean(axis=0)
        forward_surface = z < .775 or (face.normal.y < -.25 and abs(face.normal.z) < .80)
        hat_fragment = z > .775 and b > r * .85 and b > g * 1.1
        if not (.595 < z < .805 and abs(x) < .155 and -.19 < y < -.025 and forward_surface) or hat_fragment or face.index in old_hair:
            remove.append(face.index)
    delete_faces(mesh, remove)
    mesh.name = 'Aurora_BaseFace'
    mesh.data.name = 'Aurora_BaseFaceGeometry'
    for vertex in mesh.data.vertices:
        vertex.co = (vertex.co - BASE_FACE_ORIGIN) * BASE_FACE_SCALE + SKIN_FACE_ORIGIN
    for obj in imported - {mesh}:
        if obj.name in bpy.data.objects:
            bpy.data.objects.remove(obj, do_unlink=True)
    digest = hashlib.sha256()
    digest.update(np.array([v.co[:] for v in mesh.data.vertices], dtype=np.float32).tobytes())
    digest.update(np.array([i for face in mesh.data.polygons for i in face.vertices], dtype=np.int32).tobytes())
    digest.update(np.array([loop.uv[:] for loop in mesh.data.uv_layers.active.data], dtype=np.float32).tobytes())
    return mesh, digest.hexdigest()


def smooth(low, high, value):
    t = max(0., min(1., (value - low) / (high - low)))
    return t * t * (3 - 2 * t)


def separate_equipment(mesh, profile):
    """Separate held props so staffs and shields never stretch with the coat."""
    h = profile['height']
    painted = colors(mesh)
    staff_faces = []
    hand = Vector(profile['right'])
    # Staff is the isolated outer-left silhouette below the child's chin.
    # Hand skin is deliberately retained on the body.
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices) / h
        x, y, z = p
        color = painted[list(face.vertices)].mean(axis=0)
        skin = color[0] > .38 and color[0] > color[1] * 1.12 and color[1] > color[2] * 1.08 and color[2] > .10
        pole = roster.distance(p, Vector((hand.x + .01, hand.y, .04)), Vector((hand.x - .035, hand.y, .73))) < .038
        crown = x < hand.x + .035 and y < .055 and .64 < z < .92
        if (pole or crown) and not (skin and (p - hand).length < .075):
            staff_faces.append(face.index)
    staff = roster.separate_faces(mesh, staff_faces, 'Aurora_Staff')
    shield_faces = []
    for face in mesh.data.polygons:
        p = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices) / h
        x, y, z = p
        if ((x - .235) / .15) ** 2 + ((z - .39) / .18) ** 2 < 1 and y < -.075:
            shield_faces.append(face.index)
    shield = roster.separate_faces(mesh, shield_faces, 'Aurora_Shield')
    return [staff, shield]


def bind(mesh, rig, profile, skin):
    h = profile['height']
    for bone in rig.data.bones:
        mesh.vertex_groups.new(name=bone.name)
    prop = {'Aurora_Staff': 'RightHand', 'Aurora_Shield': 'LeftHand',
            'Aurora_BaseFace': 'Head'}.get(mesh.name)
    for vertex in mesh.data.vertices:
        p = vertex.co / h
        x, y, z = p
        side = 'Left' if x > 0 else 'Right'
        if prop:
            weights = [(prop, 1.)]
        elif z > profile['neck'] - .012:
            weights = [('Head', 1.)]
        elif z < .115:
            weights = [(side + 'Foot', 1.)]
        elif z < profile['hip']:
            keys = [side + 'UpLeg', side + 'Leg', side + 'Foot']
            weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local,
                        rig.data.bones[key].tail_local) + h * .025) ** 5) for key in keys]
            total = sum(w for _, w in weights)
            # Long skirts and coats follow the pelvis rather than splitting.
            skirt = skin in ('eclipse', 'scarlet', 'snow')
            hip_blend = smooth(profile['hip'] - .10, profile['hip'], z)
            if skirt:
                hem = .16 if skin == 'eclipse' else .25
                outer = max(smooth(.10, .16, abs(x)), smooth(.035, .09, abs(y)))
                hip_blend = max(hip_blend, outer * smooth(hem - .05, hem, z))
            weights = [(key, w / total * (1 - hip_blend)) for key, w in weights]
            weights.append(('Hips', hip_blend))
        else:
            # Use distance to the arm chain, with a continuous torso blend.
            arm_keys = [side + 'Arm', side + 'ForeArm', side + 'Hand']
            arm_weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local,
                            rig.data.bones[key].tail_local) + h * .028) ** 5) for key in arm_keys]
            torso_keys = ['Hips', 'Spine', 'Spine2']
            torso_weights = [(key, 1 / (roster.distance(vertex.co, rig.data.bones[key].head_local,
                              rig.data.bones[key].tail_local) + h * .025) ** 4) for key in torso_keys]
            arm_blend = smooth(.12, .19, abs(x)) * smooth(profile['hip'] + .025, profile['hip'] + .08, z)
            # The back of a cape stays on the upper body instead of its arms.
            if skin in ('scarlet', 'eclipse') and y > .055:
                arm_blend *= 1 - smooth(.055, .11, y)
            a_total = sum(w for _, w in arm_weights)
            t_total = sum(w for _, w in torso_weights)
            weights = [(key, w / a_total * arm_blend) for key, w in arm_weights]
            weights += [(key, w / t_total * (1 - arm_blend)) for key, w in torso_weights]
        total = sum(w for _, w in weights)
        for key, weight in weights:
            if weight > 1e-8:
                mesh.vertex_groups[key].add([vertex.index], weight / total, 'REPLACE')
    modifier = mesh.modifiers.new('AuroraSkin', 'ARMATURE')
    modifier.object = rig
    mesh.parent = rig


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--skin', choices=PROFILES, required=True)
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--archive', required=True)
    parser.add_argument('--base', default='Art3D/Source/RestoredAurora/Aurora-original.glb')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    source, output, archive = (Path(getattr(args, key)).resolve() for key in ('source', 'output', 'archive'))
    archive.mkdir(parents=True, exist_ok=True)
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if len(meshes) != 1:
        raise RuntimeError('Expected a single textured Tripo costume mesh')
    profile = PROFILES[args.skin]
    roster.normalize(meshes, profile['height'])
    roster.harmonize_materials(meshes)
    meshes[0].name = 'Aurora_' + args.skin
    meshes += separate_equipment(meshes[0], profile)
    removed_head_faces = remove_generated_face(meshes[0])
    base_source = Path(args.base).resolve()
    base_head, head_hash = import_original_face(base_source)
    meshes += [base_head]
    roster.SOCKETS['Aurora'] = [(-.28, -.14, .79), (.235, -.16, .42)]
    rig = roster.skeleton('Aurora', profile)
    for mesh in meshes:
        bind(mesh, rig, profile, args.skin)
    seams = weld_weights(meshes)
    clips = author(rig, 'Aurora', profile['height'])
    root = bpy.data.objects.new('Aurora_' + args.skin, None)
    bpy.context.collection.objects.link(root)
    rig.parent = root
    root.rotation_euler.z = math.pi
    bpy.context.scene.frame_set(0)
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root, rig, *meshes]:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True,
                             export_animations=True, export_animation_mode='NLA_TRACKS', export_nla_strips=True,
                             export_skins=True, export_force_sampling=True, export_frame_range=False,
                             export_cameras=False, export_lights=False)
    report = {'hero': 'Aurora', 'skin': args.skin, 'source_sha256': source_hash,
              'visual_height': profile['height'], 'gameplay_height': 1.18,
              'triangles': sum(len(o.data.polygons) for o in meshes), 'bones': len(rig.data.bones),
              'clips': clips, 'continuous_skin_seams': seams,
              'equipment_vertices': {o.name: len(o.data.vertices) for o in meshes[1:]},
              'materials': 'Approved reference, generated PBR maps, unchanged',
              'animation': 'Shared Aurora combat_animations.py and locomotion.py, fitted to costume'}
    report['identity'] = {'source': 'Art3D/Source/RestoredAurora/Aurora-original.glb',
                          'source_sha256': hashlib.sha256(base_source.read_bytes()).hexdigest(),
                          'face_mesh_uv_sha256': head_hash,
                          'facial_geometry': 'Copied from the base Aurora; uniform scale and translation only, original proportions and UVs',
                          'uniform_scale': BASE_FACE_SCALE,
                          'face_origin': list(SKIN_FACE_ORIGIN),
                          'base_face_vertices': len(base_head.data.vertices),
                          'generated_facial_faces_removed': removed_head_faces}
    if hashlib.sha256(source.read_bytes()).hexdigest() != source_hash:
        raise RuntimeError('Read-only source changed')
    (archive / (args.skin + '-rig.json')).write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    print('AURORA_SKIN_OK', json.dumps(report, ensure_ascii=False))


if __name__ == '__main__':
    main()

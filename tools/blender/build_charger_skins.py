"""Build the five approved Charger costumes from textured HD masters.

Segmentation supplies region selection only; original 4K UVs/maps are retained.
All five costumes reuse one complete head, beard and ponytail without reshaping.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from combat_animations import author
from build_aurora_skins import smooth
from remaster_aurora import (imported, classified_faces, remove_faces, reduce_mesh,
                            export, rigid, fit_arm_cloth, fit_hands)
from restore_aurora import weld_weights


def bind_body(mesh, rig, profile, config):
    """Blend the adult torso/limbs, keeping long hems on the pelvis."""
    height = profile['height']
    for bone in rig.data.bones:
        mesh.vertex_groups.new(name=bone.name)
    for vertex in mesh.data.vertices:
        x, y, z = vertex.co / height
        side = 'Left' if x > 0 else 'Right'
        if z >= profile['neck']:
            weights = [('Head', 1.)]
        elif z < .07:
            weights = [(side + 'Foot', 1.)]
        else:
            keys = [side + suffix for suffix in ('Arm', 'ForeArm', 'Hand')]
            arm_distance = min(roster.distance(vertex.co, rig.data.bones[key].head_local,
                               rig.data.bones[key].tail_local) for key in keys)
            arm = smooth(.10, .19, abs(x)) * smooth(profile['hip'] - .08,
                                                 profile['hip'] + .10, z)
            # Forearms and hands remain articulated even below the waistline.
            arm = max(arm, (1 - smooth(.035, .085, arm_distance / height)) * smooth(.11, .17, abs(x)))
            if y > .08 and z > profile['hip']:
                arm *= 1 - smooth(.08, .14, y)
            leg = (1 - smooth(profile['hip'] - .08, profile['hip'] + .02, z)) * (1 - arm)
            torso = 1 - arm - leg
            weights = []
            for chain, amount, power in [(keys, arm, 5),
                    ([side + 'UpLeg', side + 'Leg', side + 'Foot'], leg, 5),
                    (['Hips', 'Spine', 'Spine2'], torso, 4)]:
                distances = [1 / (roster.distance(vertex.co, rig.data.bones[key].head_local,
                                  rig.data.bones[key].tail_local) + height * .028) ** power for key in chain]
                total = sum(distances)
                weights += [(key, weight / total * amount) for key, weight in zip(chain, distances)]
        total = sum(weight for _, weight in weights)
        for key, weight in weights:
            if weight > 1e-8:
                mesh.vertex_groups[key].add([vertex.index], weight / total, 'REPLACE')
    modifier = mesh.modifiers.new('Charger costume skeleton', 'ARMATURE')
    modifier.object = rig
    mesh.parent = rig


def fit_garments(mesh, config, labels):
    regions = mesh.data.attributes['aurora_region']
    for entry in config.get('garments', []):
        ids = {labels.index(label) for label in entry['parts']}
        vertices = {i for face in mesh.data.polygons if regions.data[face.index].value in ids for i in face.vertices}
        for index in vertices:
            vertex = mesh.data.vertices[index]
            z = vertex.co.z / config['height']
            blend = 1 - smooth(entry['lower'], entry['upper'], z)
            if blend <= 0:
                continue
            weights = {item.group: item.weight * (1 - blend) for item in vertex.groups}
            target = mesh.vertex_groups[entry.get('bone', 'Hips')].index
            weights[target] = weights.get(target, 0) + blend
            for group, weight in weights.items():
                mesh.vertex_groups[group].add([index], weight, 'REPLACE')


def fit_grips(mesh, config):
    for fit in config.get('grips', []):
        center = Vector(fit['center'])
        for vertex in mesh.data.vertices:
            blend = 1 - smooth(fit['radius'], fit['fade'], (vertex.co - center).length)
            if blend <= 0:
                continue
            weights = {item.group: item.weight * (1 - blend) for item in vertex.groups}
            target = mesh.vertex_groups[fit['bone']].index
            weights[target] = weights.get(target, 0) + blend
            for group, weight in weights.items():
                mesh.vertex_groups[group].add([vertex.index], weight, 'REPLACE')


def laurel(config):
    """Fit a small clean bronze laurel around the shared head, not into it."""
    fit = config['laurel']
    material = bpy.data.materials.new('Charger_Laurel_Bronze')
    material.use_nodes = True
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (.72, .36, .075, 1)
    shader.inputs['Metallic'].default_value = .65
    shader.inputs['Roughness'].default_value = .38
    vertices, faces = [], []
    center = Vector(fit['center'])
    rx, ry = fit['radii']
    for index in range(24):
        angle = math.tau * index / 24
        anchor = center + Vector((rx * math.cos(angle), ry * math.sin(angle), .02 * math.sin(angle)))
        normal = Vector((math.cos(angle), math.sin(angle), .2)).normalized()
        tangent = Vector((-math.sin(angle), math.cos(angle), 0))
        outline = [(0, -.034, 0), (-.013, -.012, .003), (-.011, .015, .003),
                   (0, .034, 0), (.011, .015, .003), (.013, -.012, .003), (0, 0, .010)]
        offset = len(vertices)
        for x, y, z in outline:
            vertices.append(anchor + normal * x + tangent * y + Vector((0, 0, z)))
        for edge in range(6):
            faces.append((offset + edge, offset + (edge + 1) % 6, offset + 6))
        faces.append(tuple(offset + i for i in reversed(range(6))))
    data = bpy.data.meshes.new('Charger_LaurelGeometry')
    data.from_pydata(vertices, [], faces)
    data.materials.append(material)
    obj = bpy.data.objects.new('Charger_Laurel', data)
    bpy.context.collection.objects.link(obj)
    return obj


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', required=True)
    parser.add_argument('--parts', required=True)
    parser.add_argument('--config', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--archive', required=True)
    parser.add_argument('--skin', required=True)
    parser.add_argument('--head')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    source = Path(args.source).resolve()
    config = json.loads(Path(args.config).read_text(encoding='utf-8-sig'))
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.scene.render.fps = 30
    meshes = imported(source, config['height'])
    if len(meshes) != 1:
        raise RuntimeError('Expected a single textured HD master')
    body = meshes[0]
    groups = classified_faces(body, Path(args.parts).resolve(), config['height'])
    labels = list(groups)
    membership = body.data.attributes.new('aurora_region', 'INT', 'FACE')
    values = np.zeros(len(body.data.polygons), dtype=np.int32)
    for index, label in enumerate(labels):
        values[groups[label]] = index
    membership.data.foreach_set('value', values)
    removed = config.get('remove_parts', [])
    if 'keep_parts' in config:
        removed = [label for label in labels if label not in config['keep_parts']]
    for label in removed:
        if label not in groups:
            raise RuntimeError('Unknown local region: ' + label)
    remove_faces(body, [i for label in removed for i in groups[label]])
    for volume in config.get('remove_volumes', []):
        ids = {labels.index(label) for label in volume['parts']}
        regions = body.data.attributes['aurora_region']
        selected = []
        for face in body.data.polygons:
            p = sum((body.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
            if regions.data[face.index].value in ids and p.z > volume['min_z'] and abs(p.x) < volume['max_abs_x']:
                selected.append(face.index)
        remove_faces(body, selected)
    report = {'hero': 'Charger', 'skin': args.skin, 'source_sha256': source_hash,
              'geometry_quality': 'detailed', 'texture_resolution': 4096,
              'source_maps': 'Original HD UVs/PBR maps; segmented maps discarded'}
    if args.skin == 'head':
        if 'neck_cut_z' in config:
            bm = bmesh.new()
            bm.from_mesh(body.data)
            bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces),
                dist=1e-6, plane_co=(0, 0, config['neck_cut_z']), plane_no=(0, 0, 1), clear_inner=True)
            bm.to_mesh(body.data)
            bm.free()
            body.data.update()
        body.name = 'Charger_Head'
        body.data.name = 'Charger_CompleteHeadGeometry'
        reduce_mesh(body, config.get('budget', 40000))
        for material in body.data.materials:
            material.name = 'Charger_SharedHead_PBR4K'
            for node in material.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and node.image:
                    node.image.name = 'Charger_Head_' + node.image.name.split('_')[0]
        export([body], args.output)
    else:
        body.name = 'Charger_' + args.skin
        if 'headwear' in config:
            fit = config['headwear']
            ids = {labels.index(label) for label in fit['parts']}
            regions = body.data.attributes['aurora_region']
            vertices = {i for face in body.data.polygons if regions.data[face.index].value in ids for i in face.vertices}
            origin, scale = Vector(fit['origin']), Vector(fit['scale'])
            offset = Vector(fit.get('translation', [0, 0, 0]))
            for index in vertices:
                body.data.vertices[index].co = origin + (body.data.vertices[index].co - origin) * scale + offset
            body.data.update()
        gear = []
        for name, part_names in config['equipment'].items():
            ids = {labels.index(label) for label in part_names}
            regions = body.data.attributes['aurora_region']
            selected = [i for i, region in enumerate(regions.data) if region.value in ids]
            gear.append(roster.separate_faces(body, selected, name))
        reduce_mesh(body, config.get('body_budget', 60000))
        for mesh in gear:
            reduce_mesh(mesh, config.get('prop_budget', 10000))
        heads = imported(Path(args.head).resolve())
        if len(heads) != 1 or heads[0].name != 'Charger_Head':
            raise RuntimeError('Complete shared Charger head is missing')
        head = heads[0]
        # Keep template vertices/normals unchanged; export handles the transform.
        head.location = Vector(config.get('head_translation', [0, 0, 0]))
        roster.SOCKETS['Charger'] = config['sockets']
        rig = roster.skeleton('Charger', config['profile'])
        roster.harmonize_materials([body, *gear])
        bind_body(body, rig, config['profile'], config)
        fit_arm_cloth(body, rig, config, labels)
        fit_garments(body, config, labels)
        fit_hands(body, config, labels)
        fit_grips(body, config)
        for mesh in gear:
            rigid(mesh, rig, 'RightHand' if mesh.name == 'Charger_Hammer' else 'LeftHand')
        rigid(head, rig, 'Head')
        meshes = [body, *gear, head]
        if 'laurel' in config:
            wreath = laurel(config)
            rigid(wreath, rig, 'Head')
            meshes.append(wreath)
        seams = weld_weights([body, *gear])
        clips = author(rig, 'Charger', config['profile']['height'])
        root = bpy.data.objects.new('Charger_' + args.skin, None)
        bpy.context.collection.objects.link(root)
        rig.parent = root
        root.rotation_euler.z = math.pi
        bpy.context.scene.frame_set(0)
        export([root, rig, *meshes], args.output, True)
        report.update({'head_sha256': hashlib.sha256(Path(args.head).read_bytes()).hexdigest(),
                       'head_translation': config.get('head_translation', [0, 0, 0]),
                       'bones': len(rig.data.bones), 'clips': clips,
                       'continuous_seams': seams, 'rigid_hand_parts': config.get('rigid_hand_parts', {})})
    report['triangles'] = sum(len(face.vertices) - 2 for mesh in meshes for face in mesh.data.polygons)
    report['output_sha256'] = hashlib.sha256(Path(args.output).read_bytes()).hexdigest()
    if hashlib.sha256(source.read_bytes()).hexdigest() != source_hash:
        raise RuntimeError('Read-only master was modified')
    archive = Path(args.archive).resolve()
    archive.mkdir(parents=True, exist_ok=True)
    (archive / (args.skin + '-rig.json')).write_text(json.dumps(report, indent=2), encoding='utf-8')
    print('CHARGER_SKIN_OK', json.dumps(report))


if __name__ == '__main__':
    main()

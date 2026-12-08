"""Assemble Aurora with one complete shared head and original 4K master UVs.

Segmentation is used only as a geometric selection guide. Its resampled
materials never replace the HD master's textures. Sources remain read only.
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
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from build_aurora_skins import bind, smooth
from combat_animations import author
from restore_aurora import weld_weights


def imported(source, height=None):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    objects = set(bpy.context.scene.objects) - before
    meshes = [o for o in objects if o.type == 'MESH']
    if height:
        roster.normalize(meshes, height)
    else:
        for mesh in meshes:
            world = mesh.matrix_world.copy()
            mesh.parent = None
            mesh.matrix_world = Matrix.Identity(4)
            mesh.data.transform(world)
    for obj in objects - set(meshes):
        bpy.data.objects.remove(obj, do_unlink=True)
    return meshes


def classified_faces(mesh, parts, height):
    """Map segmented regions onto the unchanged original UV topology."""
    guides = imported(parts, height)
    labels = []
    centers = []
    for part in guides:
        for face in part.data.polygons:
            centers.append(sum((part.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices))
            labels.append(part.name)
    tree = KDTree(len(centers))
    for index, center in enumerate(centers):
        tree.insert(center, index)
    tree.balance()
    result = {}
    for face in mesh.data.polygons:
        center = sum((mesh.data.vertices[i].co for i in face.vertices), Vector()) / len(face.vertices)
        _, index, distance = tree.find(center)
        if distance > height * .012:
            raise RuntimeError('Segmentation does not match the source geometry')
        result.setdefault(labels[index], []).append(face.index)
    for part in guides:
        bpy.data.objects.remove(part, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
    return result


def remove_faces(mesh, indices):
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in indices], context='FACES')
    # Delete isolated vertices left by removed garment or head regions.
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(mesh.data)
    bm.free()
    mesh.data.update()


def reduce_mesh(mesh, budget):
    count = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    if count <= budget:
        return
    bpy.context.view_layer.objects.active = mesh
    modifier = mesh.modifiers.new('Runtime geometry budget', 'DECIMATE')
    modifier.ratio = budget / count
    modifier.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def export(objects, output, animated=False):
    Path(output).parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True,
        export_animations=animated, export_animation_mode='NLA_TRACKS', export_nla_strips=True,
        export_skins=animated, export_force_sampling=True, export_frame_range=False,
        export_cameras=False, export_lights=False)


def rigid(mesh, rig, bone):
    for item in rig.data.bones:
        mesh.vertex_groups.new(name=item.name)
    mesh.vertex_groups[bone].add(list(range(len(mesh.data.vertices))), 1., 'REPLACE')
    modifier = mesh.modifiers.new('Shared complete head', 'ARMATURE')
    modifier.object = rig
    mesh.parent = rig


def fit_arm_cloth(mesh, rig, config, labels):
    """Keep hanging sleeves on the arms even when their hems reach the legs."""
    regions = mesh.data.attributes['aurora_region']
    for side, part_names in config.get('arm_cloth', {}).items():
        ids = {labels.index(label) for label in part_names}
        vertices = {i for face in mesh.data.polygons if regions.data[face.index].value in ids for i in face.vertices}
        keys = [side + suffix for suffix in ('Arm', 'ForeArm', 'Hand')]
        for index in vertices:
            vertex = mesh.data.vertices[index]
            blend = smooth(.09, .14, abs(vertex.co.x) / config['height'])
            previous = {item.group: item.weight * (1 - blend) for item in vertex.groups}
            weights = [1 / (roster.distance(vertex.co, rig.data.bones[key].head_local,
                        rig.data.bones[key].tail_local) + config['height'] * .028) ** 5 for key in keys]
            total = sum(weights)
            for key, weight in zip(keys, weights):
                group = mesh.vertex_groups[key].index
                previous[group] = previous.get(group, 0) + weight / total * blend
            for group, weight in previous.items():
                mesh.vertex_groups[group].add([index], weight, 'REPLACE')


def fit_hands(mesh, config, labels):
    """Keep complete palms/fingers rigid with the held prop during casting."""
    regions = mesh.data.attributes['aurora_region']
    for bone, part_names in config.get('rigid_hand_parts', {}).items():
        ids = {labels.index(label) for label in part_names}
        vertices = list({i for face in mesh.data.polygons
                         if regions.data[face.index].value in ids for i in face.vertices})
        if not vertices:
            raise RuntimeError('Hand region missing: ' + bone)
        for group in mesh.vertex_groups:
            group.remove(vertices)
        mesh.vertex_groups[bone].add(vertices, 1., 'REPLACE')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', required=True)
    parser.add_argument('--parts', required=True)
    parser.add_argument('--config', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--archive', required=True)
    parser.add_argument('--skin', default='head')
    parser.add_argument('--head')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    source = Path(args.source).resolve()
    config = json.loads(Path(args.config).read_text(encoding='utf-8-sig'))
    height = config['height']
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.scene.render.fps = 30
    meshes = imported(source, height)
    if len(meshes) != 1:
        raise RuntimeError('Expected one textured HD master')
    body = meshes[0]
    groups = classified_faces(body, Path(args.parts).resolve(), height)
    labels = list(groups)
    membership = body.data.attributes.new('aurora_region', 'INT', 'FACE')
    values = np.zeros(len(body.data.polygons), dtype=np.int32)
    for index, label in enumerate(labels):
        values[groups[label]] = index
    membership.data.foreach_set('value', values)
    for label in config['remove_parts']:
        if label not in groups:
            raise RuntimeError('Unknown local segmentation label: ' + label)
    remove_faces(body, [index for label in config['remove_parts'] for index in groups[label]])
    if 'headwear' in config:
        fit = config['headwear']
        part_ids = {labels.index(label) for label in fit['parts']}
        membership = body.data.attributes['aurora_region']
        vertices = {vertex for face in body.data.polygons
                    if membership.data[face.index].value in part_ids for vertex in face.vertices}
        origin, scale = Vector(fit['origin']), Vector(fit['scale'])
        for index in vertices:
            body.data.vertices[index].co = origin + (body.data.vertices[index].co - origin) * scale
        body.data.update()
    report = {'skin': args.skin, 'source_sha256': source_hash,
              'geometry_quality': 'detailed', 'texture_resolution': 4096,
              'removed_regions': config['remove_parts'],
              'texture_source': 'Original HD master UVs and PBR maps; segmentation textures discarded'}
    if args.skin == 'head':
        body.name = 'Aurora_Head'
        body.data.name = 'Aurora_CompleteHeadGeometry'
        reduce_mesh(body, config.get('budget', 45000))
        for material in body.data.materials:
            material.name = 'Aurora_CanonicalHead_PBR4K'
            for node in material.node_tree.nodes:
                if node.type == 'TEX_IMAGE' and node.image:
                    node.image.name = 'Aurora_Head_' + node.image.name.split('_')[0]
        export([body], args.output)
    else:
        body.name = 'Aurora_' + args.skin
        gear = []
        for name, part_names in config['equipment'].items():
            part_ids = {labels.index(label) for label in part_names}
            # Blender preserves the face attribute through deletion/separation.
            membership = body.data.attributes['aurora_region']
            selected = [index for index, item in enumerate(membership.data) if item.value in part_ids]
            gear.append(roster.separate_faces(body, selected, name))
        reduce_mesh(body, config.get('body_budget', 55000))
        for mesh in gear:
            reduce_mesh(mesh, config.get('prop_budget', 12000))
        heads = imported(Path(args.head).resolve())
        if len(heads) != 1 or heads[0].name != 'Aurora_Head':
            raise RuntimeError('Canonical complete head is missing')
        head = heads[0]
        # Position the complete module without modifying its vertex coordinates.
        # Baking small offsets into float32 geometry can recalculate unstable
        # normals on tiny hair-tip triangles during export.
        head.location = Vector(config['head_translation'])
        profile = config['profile']
        roster.SOCKETS['Aurora'] = config['sockets']
        rig = roster.skeleton('Aurora', profile)
        roster.harmonize_materials([body, *gear])
        for mesh in [body, *gear]:
            bind(mesh, rig, profile, args.skin)
        fit_arm_cloth(body, rig, config, labels)
        fit_hands(body, config, labels)
        rigid(head, rig, 'Head')
        seams = weld_weights([body, *gear])
        clips = author(rig, 'Aurora', profile['height'])
        root = bpy.data.objects.new('Aurora_' + args.skin, None)
        bpy.context.collection.objects.link(root)
        rig.parent = root
        root.rotation_euler.z = math.pi
        bpy.context.scene.frame_set(0)
        meshes = [body, *gear, head]
        export([root, rig, *meshes], args.output, True)
        report.update({'head_sha256': hashlib.sha256(Path(args.head).read_bytes()).hexdigest(),
                       'head_translation': config['head_translation'], 'bones': len(rig.data.bones),
                       'clips': clips, 'continuous_skin_seams': seams})
    report['triangles'] = sum(len(o.data.polygons) for o in meshes)
    report['output_sha256'] = hashlib.sha256(Path(args.output).read_bytes()).hexdigest()
    archive = Path(args.archive).resolve()
    archive.mkdir(parents=True, exist_ok=True)
    (archive / (args.skin + '-rig.json')).write_text(json.dumps(report, indent=2), encoding='utf-8')
    if hashlib.sha256(source.read_bytes()).hexdigest() != source_hash:
        raise RuntimeError('Read-only source was changed')
    print('AURORA_REMASTER_OK', json.dumps(report))


if __name__ == '__main__':
    main()

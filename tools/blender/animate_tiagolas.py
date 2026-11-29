"""Blender 5.x: build editable, in-place clips from the Tripo Mixamo rig.

blender --background --python tools/blender/animate_tiagolas.py -- --source rig.glb --output Art3D/Tiagolas/Tiagolas.glb
The input is preserved. No studio objects, cameras or lights enter the runtime GLB.
"""
import argparse
import math
import sys
from pathlib import Path
import bpy
from mathutils import Quaternion, Vector

parser = argparse.ArgumentParser()
parser.add_argument('--source', required=True)
parser.add_argument('--output', required=True)
args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path(args.source).resolve()))
rig = next(o for o in bpy.context.scene.objects if o.type == 'ARMATURE')
rig.name = 'TiagolasRig'
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' and m.object == rig for m in o.modifiers)]
# Keep rigid gear rigid. Auto-skinning assigns sword tips to individual fingers
# and some disconnected toe caps to the other leg. Never deform metal or boots.
for mesh in meshes:
    rigid_vertices = {}
    for vertex in mesh.data.vertices:
        x, y, z = vertex.co
        rigid = None
        if z < .115:
            rigid = 'LeftFoot' if y > 0 else 'RightFoot'
        elif z > .58 and abs(y) > .305:
            rigid = 'LeftHand' if y > 0 else 'RightHand'
        if rigid:
            rigid_vertices.setdefault('mixamorig:' + rigid, []).append(vertex.index)
    all_rigid = [index for indices in rigid_vertices.values() for index in indices]
    for group in mesh.vertex_groups:
        group.remove(all_rigid)
    for name, indices in rigid_vertices.items():
        mesh.vertex_groups[name].add(indices, 1, 'REPLACE')
# Tripo's normalized model faces Blender +X. Our runtime faces Godot -Z.
root = bpy.data.objects.new('Tiagolas', None)
bpy.context.collection.objects.link(root)
for obj in list(bpy.context.scene.objects):
    if obj != root and obj.parent is None:
        obj.parent = root
root.rotation_euler.z = math.pi / 2
root.scale = (1.8,) * 3
bpy.context.scene.render.fps = 30

def pose(name, axis, degrees):
    bone = rig.pose.bones.get('mixamorig:' + name)
    if bone is None:
        return
    # Desired offsets use the original armature's axes, independent of bone roll.
    rest = bone.bone.matrix_local.to_quaternion()
    bone.rotation_quaternion = bone.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis), math.radians(degrees)) @ rest

clips = {'idle': (2.0, True), 'run': (.72, True), 'dual_attack': (.72, False),
         'cross': (.68, False), 'dash': (.65, True), 'guard': (.8, False),
         'spin': (.7, True), 'hit': (.28, False), 'death': (1.1, False)}
rig.animation_data_create()
for name, (duration, looping) in clips.items():
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    frames = round(duration * 30)
    for frame in range(frames + 1):
        t = frame / frames
        for bone in rig.pose.bones:
            bone.rotation_mode = 'QUATERNION'
            bone.rotation_quaternion = (1, 0, 0, 0)
            bone.location = (0, 0, 0)
            bone.scale = (1, 1, 1)
        wave = math.sin(t * math.tau)
        bob = 0.0
        if name == 'idle':
            pose('Spine2', (0, 1, 0), 1.8 * wave)
            pose('LeftArm', (0, 0, 1), 2 * wave)
            pose('RightArm', (0, 0, 1), -2 * wave)
            bob = .002 * wave
        elif name == 'run':
            for side, sign in [('Left', 1), ('Right', -1)]:
                stride = wave * sign
                pose(side + 'UpLeg', (0, 1, 0), 29 * stride)
                pose(side + 'Leg', (0, 1, 0), -36 * max(0, -stride))
                pose(side + 'Foot', (0, 1, 0), 12 * max(0, stride))
                pose(side + 'Arm', (0, 1, 0), -18 * stride)
                pose(side + 'ForeArm', (0, 1, 0), -12 * max(0, stride))
            pose('Spine2', (0, 0, 1), 4 * wave)
            bob = .012 * (1 - math.cos(t * math.tau * 2))
        elif name in ('dual_attack', 'cross'):
            # Anticipation, contact, follow-through, recovery. The swords stay in the hands.
            a = math.sin(math.pi * min(t / .48, 1))
            b = math.sin(math.pi * max(0, min((t - .25) / .5, 1)))
            pose('Spine2', (0, 0, 1), (a - b) * 22)
            left = a if name == 'cross' else b
            pose('RightArm', (0, 0, 1), 85 * a)
            pose('LeftArm', (0, 0, 1), -85 * left)
            pose('RightArm', (1, 0, 0), -25 * a)
            pose('LeftArm', (1, 0, 0), 25 * left)
            pose('RightForeArm', (0, 1, 0), -45 * a)
            pose('LeftForeArm', (0, 1, 0), -45 * left)
            pose('RightForeArm', (0, 0, 1), 40 * a)
            pose('LeftForeArm', (0, 0, 1), -40 * left)
            bob = -.012 * max(a, b)
        elif name == 'dash':
            pose('Spine', (0, 1, 0), 15)
            pose('LeftUpLeg', (0, 1, 0), 22 * wave)
            pose('RightUpLeg', (0, 1, 0), -22 * wave)
            pose('LeftArm', (0, 1, 0), -25)
            pose('RightArm', (0, 1, 0), -25)
            bob = -.025
        elif name == 'guard':
            hold = min(1, t / .22, (1 - t) / .22)
            pose('RightArm', (0, 0, 1), 100 * hold)
            pose('LeftArm', (0, 0, 1), -100 * hold)
            pose('RightArm', (1, 0, 0), -20 * hold)
            pose('LeftArm', (1, 0, 0), 20 * hold)
            pose('LeftForeArm', (0, 1, 0), -35 * hold)
            pose('RightForeArm', (0, 1, 0), -35 * hold)
            bob = -.018 * hold
        elif name == 'spin':
            pose('Hips', (0, 0, 1), t * 360)
            pose('LeftArm', (1, 0, 0), -22)
            pose('RightArm', (1, 0, 0), 22)
            bob = .008 * (1 - math.cos(t * math.tau * 2))
        elif name == 'hit':
            pose('Spine2', (0, 1, 0), -16 * math.sin(t * math.pi))
        elif name == 'death':
            fall = min(1, t / .78)
            fall = fall * fall * (3 - 2 * fall)
            pose('Hips', (0, 1, 0), -83 * fall)
            pose('LeftUpLeg', (0, 1, 0), 32 * fall)
            pose('RightUpLeg', (0, 1, 0), 20 * fall)
            bob = -.28 * fall
        hips = rig.pose.bones['mixamorig:Hips']
        hips.location = hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0, 0, bob))
        for bone in rig.pose.bones:
            bone.keyframe_insert('rotation_quaternion', frame=frame, group=bone.name)
            if bone == hips:
                bone.keyframe_insert('location', frame=frame, group=bone.name)
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
rig.animation_data.action = None
for bone in rig.pose.bones:
    bone.rotation_quaternion = (1, 0, 0, 0)
    bone.location = (0, 0, 0)
bpy.context.scene.frame_set(0)
out = Path(args.output).resolve()
out.parent.mkdir(parents=True, exist_ok=True)
source_dir = out.parent.parent / 'Source'
source_dir.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(source_dir / 'Tiagolas-animado.blend'))
bpy.ops.object.select_all(action='DESELECT')
for obj in [root, rig, *meshes]:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out), export_format='GLB', export_animations=True,
    export_animation_mode='NLA_TRACKS', export_nla_strips=True, export_skins=True,
    export_force_sampling=True, export_frame_range=False, export_cameras=False,
    export_lights=False, export_apply=False, export_optimize_animation_size=True, use_selection=True)
print('TIAGOLAS_EXPORT_OK', len(rig.data.bones), 'bones;', len(clips), 'clips;', out.stat().st_size, 'bytes')

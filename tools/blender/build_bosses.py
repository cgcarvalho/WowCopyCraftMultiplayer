"""Original rigged Forgemaster and Storm Admiral, using the game's Blender pipeline."""
import argparse
import math
import sys
from pathlib import Path
import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_arenas as art
import build_unified_roster as shared
from combat_animations import author


def author_boss_actions(rig, spells):
    def reset():
        for bone in rig.pose.bones:
            bone.rotation_quaternion = (1, 0, 0, 0)
            bone.location = (0, 0, 0)

    for spell in spells:
        for preparing in [True, False]:
            name = ('prepare_' if preparing else '') + spell
            action = bpy.data.actions.new(name)
            rig.animation_data.action = action
            count = 36 if preparing else 24
            for frame in range(count + 1):
                reset()
                t = frame / count
                power = min(1, t * 2.5) if preparing else math.sin(t * math.pi)
                arm_angle = -100 if spell in ['hammer', 'overheat'] else -65
                for bone_name, axis, angle in [
                    ('RightArm', (1, 0, 0), arm_angle),
                    ('LeftArm', (1, 0, 0), -65 if spell in ['tide', 'overheat', 'storm_mark'] else -15),
                    ('Spine2', (0, 0, 1), 12 if spell in ['hammer', 'broadside'] else -8),
                    ('Head', (1, 0, 0), -8),
                ]:
                    bone = rig.pose.bones.get(bone_name)
                    if bone:
                        rest = bone.bone.matrix_local.to_quaternion()
                        bone.rotation_quaternion = rest.inverted() @ Quaternion(Vector(axis), math.radians(angle) * power) @ rest
                for bone in rig.pose.bones:
                    bone.keyframe_insert('rotation_quaternion', frame=frame)
                    bone.keyframe_insert('location', frame=frame)
            track = rig.animation_data.nla_tracks.new()
            track.name = name
            track.strips.new(name, 0, action)
    rig.animation_data.action = None
    reset()


def build(name, source, output):
    forge = name == 'ForgeColossus'
    art.setup('forge' if forge else 'dock')
    bpy.context.scene.render.fps = 30
    art.material('plate', '775743' if forge else '244654', .52, .65 if forge else .25)
    art.material('dark_joint', '252d35', .8)
    art.material('trim', 'c49b62', .42, .65)
    art.material('coat', '223d52', .87)
    art.material('core', 'ff9041' if forge else '72dff0', .4, .05, 1.8)
    art.material('spectral_skin', '6c9ea8', .7)
    art.material('sea_beard', '284e61', .86)
    profile = shared.PROFILES['SirGura'].copy()
    shared.SOCKETS[name] = shared.SOCKETS['SirGura']
    rig = shared.skeleton(name, profile)
    parts = []

    def bind(obj, bone):
        # Curved braid details must be meshes before receiving deformation weights.
        if obj.type == 'CURVE':
            bpy.ops.object.select_all(action='DESELECT')
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.convert(target='MESH')
            obj = bpy.context.object
        obj.vertex_groups.new(name=bone).add(list(range(len(obj.data.vertices))), 1, 'REPLACE')
        parts.append(obj)
        return obj

    def convert(vec):
        return (vec.x, vec.z, -vec.y)

    bind(art.orb((0, 1.12, 0), .35 if forge else .29, 'plate', (1.1 if forge else 1, 1, .65), 'Segmented breastplate'), 'Spine2')
    bind(art.box((0, .88, .01), (.49, .28, .32), 'dark_joint', .05, 'Waist articulation'), 'Spine')
    bind(art.box((0, .79, .015), (.52, .16, .34), 'plate', .04, 'Armored belt'), 'Hips')
    bind(art.orb((0, 1.58, 0), .2, 'plate' if forge else 'spectral_skin', (1, 1.12, .9), 'Closed forged mask' if forge else 'Spectral admiral face'), 'Head')
    for x in [-.085, .085]:
        bind(art.box((x, 1.61, .18), (.085, .028, .025), 'core', .006, 'Eye slit'), 'Head')
    if forge:
        bind(art.orb((0, 1.16, .205), .15, 'dark_joint', (1, 1, .35), 'Furnace housing'), 'Spine2')
        bind(art.orb((0, 1.16, .242), .105, 'core', (1, 1, .25), 'Exposed furnace core'), 'Spine2')
        for x in [-.22, .22]:
            bind(art.cyl((x, 1.48, -.16), .07, .5, 'dark_joint', 10), 'Spine2')
            bind(art.ring((x, 1.71, -.16), .075, 'trim', .014), 'Spine2')
        for x in [-.16, .16]:
            bind(art.cyl((x, 1.84, 0), .07, .28, 'trim', 6, .02), 'Head')
    else:
        # A broad tricorn, high collar and long split coat distinguish the silhouette.
        outline = [(-.44, 1.81, .22), (.44, 1.81, .22), (0, 1.84, -.43)]
        vertices = [art.v(p) for p in outline] + [art.v((x, y+.065, z)) for x, y, z in outline]
        mesh = bpy.data.meshes.new('Tricorn raised rim')
        mesh.from_pydata(vertices, [], [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
        hat = bpy.data.objects.new('Triangular admiral brim', mesh)
        bpy.context.collection.objects.link(hat)
        bind(art.finish(hat, 'Tricorn raised brim', 'coat', .022), 'Head')
        bind(art.pipe(outline+[outline[0]], .014, 'trim', 'Golden hat braid'), 'Head')
        bind(art.orb((0, 1.88, -.02), .19, 'coat', (1.2, .65, 1), 'Tricorn crown'), 'Head')
        bind(art.orb((0, 1.55, .18), .07, 'spectral_skin', (.65, 1.3, 1), 'Aquiline nose'), 'Head')
        for x in [-.11, -.055, 0, .055, .11]:
            bind(art.orb((x, 1.39+abs(x)*.6, .145), .095, 'sea_beard', (.58, 1.5, .65), 'Wind swept beard lock'), 'Head')
        bind(art.box((0, 1.7, -.11), (.5, .22, .14), 'coat', .03, 'Raised collar'), 'Neck')
        for side, sign in [('Left', 1), ('Right', -1)]:
            bind(art.box((sign * .14, .55, -.09), (.27, .76, .23), 'coat', .04, 'Split naval coat'), side + 'UpLeg')
            bind(art.box((sign * .14, .53, .04), (.025, .7, .028), 'trim', .008, 'Coat braid'), side + 'UpLeg')
        for y in [1.02, 1.12, 1.22]:
            for x in [-.12, .12]: bind(art.orb((x, y, .19), .023, 'trim', name='Brass button'), 'Spine2')
    for side, sign in [('Left', 1), ('Right', -1)]:
        for suffix, radius in [('UpLeg', .12), ('Leg', .10), ('Arm', .12 if forge else .085), ('ForeArm', .11 if forge else .08)]:
            bone = rig.data.bones[side + suffix]
            start, end = bone.head_local, bone.tail_local
            bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=radius, radius2=radius * .85, depth=(end-start).length*.87, location=(start+end)*.5)
            obj = bpy.context.object
            obj.rotation_euler = (end-start).to_track_quat('Z', 'Y').to_euler()
            bind(art.finish(obj, side+' articulated '+suffix, 'plate' if forge or suffix in ['Leg', 'ForeArm'] else 'coat', .015), side+suffix)
        shoulder = convert(rig.data.bones[side+'Arm'].head_local)
        bind(art.orb(shoulder, .25 if forge else .17, 'plate', (1, .7, .8), 'Layered pauldron'), side+'Arm')
        bind(art.orb(convert(rig.data.bones[side+'Hand'].head_local), .10, 'plate', name='Gauntlet'), side+'Hand')
        bind(art.box((sign*.18, .12, .1), (.26, .24, .44), 'plate', .04, 'Grounded boot'), side+'Foot')
    hand = convert(rig.data.bones['RightHand'].head_local)
    x, y, z = hand
    bind(art.cyl((x, y+.25, z), .035, .7, 'dark_joint', 10), 'RightHand')
    if forge:
        bind(art.box((x, y+.62, z), (.55, .23, .24), 'plate', .045, 'Colossal forging hammer'), 'RightHand')
        for dx in [-.28, .28]: bind(art.box((x+dx, y+.62, z), (.04, .22, .23), 'trim', .01), 'RightHand')
    else:
        bind(art.cyl((x, y+.62, z), .065, .5, 'trim', 4, .012, 'Storm saber'), 'RightHand')
        left = convert(rig.data.bones['LeftHand'].head_local)
        bind(art.orb(left, .10, 'core', name='Storm focus'), 'LeftHand')
    for obj in parts:
        obj.modifiers.new('Boss deformation rig', 'ARMATURE').object = rig
        obj.parent = rig
    author(rig, 'SirGura', profile['height'])
    author_boss_actions(rig, ['hammer', 'furnace', 'overheat'] if forge else ['broadside', 'tide', 'storm_mark'])
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    rig.parent = root
    root.rotation_euler.z = math.pi
    root.scale = ((2.85 if forge else 2.55) / 2.02,) * 3
    destination = output / name
    destination.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source / (name+'.blend')))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root, rig, *parts]: obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(destination/(name+'.glb')), export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_frame_range=False)
    print('BOSS_BUILD_OK', name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    source, output = Path(args.source).resolve(), Path(args.output).resolve()
    source.mkdir(parents=True, exist_ok=True)
    (source/'.gdignore').write_text('')
    for name in ['ForgeColossus', 'StormAdmiral']: build(name, source, output)


if __name__ == '__main__': main()

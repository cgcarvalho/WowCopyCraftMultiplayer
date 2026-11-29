"""Local, reproducible humanoid rigs and in-place animation for the 3D roster.

Original exports are read only. Aurora uses her completed Tripo rig. Other rigs,
weights, all animation clips and the initial Teo model are authored locally.
"""
import argparse, json, math, sys
from pathlib import Path
import bpy
from mathutils import Vector, Quaternion

parser = argparse.ArgumentParser()
parser.add_argument('--models', required=True)
parser.add_argument('--aurora-rig', required=True)
parser.add_argument('--output', required=True)
args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
output = Path(args.output).resolve()
source = output / 'Source'
source.mkdir(parents=True, exist_ok=True)

def skeleton(name, height):
    bpy.ops.object.armature_add()
    rig = bpy.context.object
    rig.name = name + 'Rig'
    bpy.ops.object.mode_set(mode='EDIT')
    rig.data.edit_bones.remove(rig.data.edit_bones[0])
    chibi = name in ('SirGura', 'Charger')
    hip = .32 if chibi else .43
    shoulder = .52 if chibi else .69
    neck = .59 if chibi else .78
    coords = {
        'Hips': ((0, 0, hip), (0, 0, hip + .08), None),
        'Spine': ((0, 0, hip + .08), (0, 0, shoulder - .06), 'Hips'),
        'Spine2': ((0, 0, shoulder - .06), (0, 0, neck), 'Spine'),
        'Head': ((0, 0, neck), (0, 0, .97), 'Spine2'),
    }
    for side, sign in [('Left', 1), ('Right', -1)]:
        hand_x = .28
        hand_z = shoulder - .16
        if name == 'Lulu':
            hand_x = .34 if sign > 0 else .02
            hand_z = .51 if sign > 0 else .55
        coords[side+'UpLeg'] = ((sign*.095, 0, hip), (sign*.12, -.01, hip*.5), 'Hips')
        coords[side+'Leg'] = ((sign*.12, -.01, hip*.5), (sign*.14, 0, .055), side+'UpLeg')
        coords[side+'Foot'] = ((sign*.14, 0, .055), (sign*.14, -.1, .03), side+'Leg')
        coords[side+'Arm'] = ((sign*.16, 0, shoulder), (sign*.24, -.04, shoulder-.10), 'Spine2')
        coords[side+'ForeArm'] = ((sign*.24, -.04, shoulder-.10), (sign*hand_x, -.13, hand_z), side+'Arm')
        coords[side+'Hand'] = ((sign*hand_x, -.13, hand_z), (sign*hand_x, -.20, hand_z), side+'ForeArm')
    for key, (head, tail, parent) in coords.items():
        bone = rig.data.edit_bones.new(key)
        bone.head = Vector(head) * height
        bone.tail = Vector(tail) * height
        if parent:
            bone.parent = rig.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig

def distance(point, a, b):
    ab = b-a
    t = max(0, min(1, (point-a).dot(ab) / max(ab.length_squared, 1e-8)))
    return (point-a-ab*t).length

def skin(mesh, rig, name, height):
    for bone in rig.data.bones:
        mesh.vertex_groups.new(name=bone.name)
    for vertex in mesh.data.vertices:
        p = mesh.matrix_world @ vertex.co
        x,y,z = p / height
        side = 'Left' if x > 0 else 'Right'
        if z < .085:
            choices = [(side+'Foot', 1)]
        elif name in ('SirGura','Charger') and abs(x) > .24 and z > .29:
            choices = [(side+'Hand', 1)]
        elif name == 'Lulu' and x > .30:
            choices = [('LeftHand', 1)]
        elif z > (.60 if name in ('SirGura','Charger') else .77) and abs(x) < .24:
            choices = [('Head', 1)]
        else:
            candidates = []
            for bone in rig.data.bones:
                if bone.name == 'Head' and z < .53:
                    continue
                candidates.append((bone.name, distance(p, bone.head_local, bone.tail_local)))
            candidates.sort(key=lambda item:item[1])
            choices = [(key, 1 / (dist + height*.025)**5) for key,dist in candidates[:3]]
        total = sum(weight for _,weight in choices)
        for key,weight in choices:
            mesh.vertex_groups[key].add([vertex.index], weight/total, 'REPLACE')
    modifier = mesh.modifiers.new('Humanoid Skin', 'ARMATURE')
    modifier.object = rig
    mesh.parent = rig
    mesh.matrix_parent_inverse = rig.matrix_world.inverted()

def material(name, color, metallic=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color,1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*color,1)
    shader.inputs['Metallic'].default_value = metallic
    shader.inputs['Roughness'].default_value = .45
    return mat

def engineer(rig):
    skin_mat = material('Warm skin', (.56,.30,.15))
    shirt = material('Ochre work shirt', (.66,.40,.10))
    leather = material('Oxide leather apron', (.32,.075,.025))
    dark = material('Work boots and gloves', (.075,.045,.025))
    brass = material('Brass instruments', (.60,.34,.07), .7)
    copper = material('Copper pressure tanks', (.40,.13,.055), .65)
    steel = material('Steel tools', (.21,.25,.28), .8)
    hair = material('Dark curls', (.065,.028,.014))
    ivory = material('Ivory', (.9,.85,.68))
    glass = material('Goggle lenses', (.10,.32,.36), .5)
    meshes=[]
    def part(name, loc, scale, mat, bone, sphere=True):
        if sphere:
            bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=loc)
        else:
            bpy.ops.mesh.primitive_cube_add(size=2, location=loc)
        obj=bpy.context.object;obj.name=name;obj.scale=scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        obj.data.materials.append(mat)
        if not sphere:
            bevel=obj.modifiers.new('Soft edges','BEVEL');bevel.width=.022;bevel.segments=2
            bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=bevel.name)
        for polygon in obj.data.polygons:polygon.use_smooth=True
        obj.vertex_groups.new(name=bone).add(list(range(len(obj.data.vertices))),1,'REPLACE')
        mod=obj.modifiers.new('Rigid skin','ARMATURE');mod.object=rig
        obj.parent=rig;meshes.append(obj)
        return obj
    def limb(name,a,b,radius,mat,bone):
        delta=Vector(b)-Vector(a)
        obj=part(name,(Vector(a)+Vector(b))*.5,(radius,radius,delta.length*.5+radius*.3),mat,bone)
        obj.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
    part('Shirt torso',(0,0,1.02),(.27,.16,.31),shirt,'Spine2')
    part('Apron front',(0,-.158,.97),(.225,.035,.32),leather,'Spine')
    part('Apron pocket',(0,-.205,.88),(.15,.025,.10),leather,'Spine',False)
    part('Belt',(0,0,.81),(.27,.17,.045),dark,'Hips',False)
    part('Brass buckle',(0,-.185,.81),(.055,.018,.04),brass,'Hips',False)
    part('Head',(0,-.015,1.53),(.21,.18,.235),skin_mat,'Head')
    part('Nose',(0,-.185,1.51),(.045,.055,.04),skin_mat,'Head')
    part('Smile',(0,-.183,1.435),(.095,.015,.024),ivory,'Head')
    part('Chin beard',(0,-.05,1.36),(.12,.13,.04),hair,'Head')
    for sign in [-1,1]:
        part('Ear',(sign*.21,-.015,1.52),(.036,.04,.06),skin_mat,'Head')
        part('Eye',(sign*.075,-.181,1.57),(.038,.012,.029),ivory,'Head')
        part('Pupil',(sign*.073,-.194,1.57),(.017,.008,.022),dark,'Head')
        part('Goggle frame',(sign*.09,-.143,1.72),(.073,.035,.048),brass,'Head')
        part('Goggle glass',(sign*.09,-.173,1.72),(.052,.013,.031),glass,'Head')
        part('Tank',(sign*.105,.225,1.09),(.086,.09,.25),copper,'Spine2')
        part('Tank brass band',(sign*.105,.225,1.09),(.093,.095,.035),brass,'Spine2')
        side='Left' if sign>0 else 'Right'
        for suffix in ['UpLeg','Leg','Arm','ForeArm']:
            bone=rig.data.bones[side+suffix]
            limb(side+suffix,bone.head_local,bone.tail_local,.085 if 'Leg' in suffix else .065,shirt if 'Arm' in suffix else dark,side+suffix)
        hand=rig.data.bones[side+'Hand'].head_local
        part(side+'Glove',hand,(.08,.07,.08),dark,side+'Hand')
        part(side+'Boot',(sign*.252,-.06,.075),(.105,.17,.075),dark,side+'Foot',False)
    for i in range(12):
        angle=i*math.tau/12
        part('Curl',(.17*math.cos(angle),.11*math.sin(angle),1.72+math.sin(i*2)*.025),(.075,.065,.07),hair,'Head')
    right=rig.data.bones['RightHand'].head_local
    part('Rivet gun',right+Vector((0,-.13,0)),(.06,.17,.06),brass,'RightHand',False)
    part('Gun nozzle',right+Vector((0,-.30,0)),(.027,.09,.027),steel,'RightHand',False)
    left=rig.data.bones['LeftHand'].head_local
    part('Field beacon',left+Vector((0,0,.11)),(.06,.06,.12),brass,'LeftHand',False)
    part('Beacon glow',left+Vector((0,-.03,.15)),(.04,.04,.055),shirt,'LeftHand')
    return meshes

def animate(rig, name, height, tripo=False):
    prefix='mixamorig:' if tripo else ''
    def pose(key,axis,degrees):
        bone=rig.pose.bones.get(prefix+key)
        if bone is None:return
        axis=Vector(axis)
        if tripo:axis=Vector((-axis.y,axis.x,axis.z))
        rest=bone.bone.matrix_local.to_quaternion()
        bone.rotation_quaternion=bone.rotation_quaternion @ rest.inverted() @ Quaternion(axis,math.radians(degrees)) @ rest
    rig.animation_data_create()
    clips={'idle':2,'run':.8,'dual_attack':.7,'cross':.7,'dash':.7,'guard':.8,'spin':.8,'hit':.3,'death':1.1,'cast':1,'shoot':.8}
    for clip,duration in clips.items():
        action=bpy.data.actions.new(clip);rig.animation_data.action=action
        count=round(duration*30)
        for frame in range(count+1):
            t=frame/count;wave=math.sin(t*math.tau);pulse=math.sin(t*math.pi)
            for bone in rig.pose.bones:
                bone.rotation_mode='QUATERNION';bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
            bob=0
            if clip=='idle':
                pose('Spine2',(1,0,0),wave*1.2);bob=.002*wave
            elif clip in ['run','dash']:
                for side,sign in [('Left',1),('Right',-1)]:
                    pose(side+'UpLeg',(1,0,0),wave*sign*23)
                    pose(side+'Leg',(1,0,0),max(0,-wave*sign)*32)
                    pose(side+'Arm',(1,0,0),wave*sign*-8)
                bob=.007*(1-math.cos(t*math.tau*2))
            elif clip in ['dual_attack','cross']:
                pose('Spine2',(0,0,1),pulse*12)
                pose('RightArm',(1,0,0),pulse*-38)
                pose('RightForeArm',(0,0,1),pulse*18)
                if clip=='cross':pose('LeftArm',(1,0,0),pulse*-15)
            elif clip in ['cast','guard']:
                pose('LeftArm',(1,0,0),pulse*-18)
                pose('RightArm',(1,0,0),pulse*-16)
                pose('Spine2',(0,0,1),pulse*5)
            elif clip=='shoot':
                pose('RightForeArm',(1,0,0),-pulse*12)
                pose('Spine2',(1,0,0),pulse*5)
            elif clip=='spin':pose('Hips',(0,0,1),t*360)
            elif clip=='hit':pose('Spine2',(1,0,0),pulse*-12)
            elif clip=='death':
                fall=min(1,t/.8);fall=fall*fall*(3-2*fall)
                pose('Hips',(1,0,0),-82*fall);bob=-.24*fall
            hips=rig.pose.bones[prefix+'Hips']
            hips.location=hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,bob*(1 if tripo else height)))
            for bone in rig.pose.bones:
                bone.keyframe_insert('rotation_quaternion',frame=frame,group=bone.name)
                if bone==hips:bone.keyframe_insert('location',frame=frame,group=bone.name)
        track=rig.animation_data.nla_tracks.new();track.name=clip;track.strips.new(clip,0,action)
    rig.animation_data.action=None
    for bone in rig.pose.bones:bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
    return list(clips)

report=[]
for name,file,height in [('Aurora','Aurora',1.65),('SirGura','SirGura',1.8),('Charger','Charger',1.8),('Lulu','Luluzinha',1.8),('Teo',None,1.8)]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    if name=='Aurora':
        bpy.ops.import_scene.gltf(filepath=str(Path(args.aurora_rig).resolve()))
        rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
        meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.vertex_groups]
    else:
        rig=skeleton(name,height)
        if file:
            bpy.ops.import_scene.gltf(filepath=str(Path(args.models)/ (file+'.glb')))
            meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.hide_render]
            for mesh in meshes:skin(mesh,rig,name,height)
        else:meshes=engineer(rig)
    rig.name=name+'Rig'
    clips=animate(rig,name,height,name=='Aurora')
    root=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(root)
    rig.parent=root
    root.rotation_euler.z=math.pi/2 if name=='Aurora' else math.pi
    if name=='Aurora':root.scale=(height,)*3
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source/(name+'-animado.blend')))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*meshes]:obj.select_set(True)
    folder=output/name;folder.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(folder/(name+'.glb')),export_format='GLB',use_selection=True,
        export_animations=True,export_animation_mode='NLA_TRACKS',export_nla_strips=True,
        export_skins=True,export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False)
    report.append({'hero':name,'bones':len(rig.data.bones),'clips':clips,'rig':'Tripo completed rig' if name=='Aurora' else 'Local Blender humanoid', 'model':'Initial local engineer model' if name=='Teo' else 'Existing user model'})
    print('HERO_EXPORT_OK',name,len(rig.data.bones))
(source/'roster-provenance.json').write_text(json.dumps(report,indent=2),encoding='utf-8')

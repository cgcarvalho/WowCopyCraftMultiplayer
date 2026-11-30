"""Build the approved six-hero roster from decoded Tripo meshes.

Blender 5.3, in-place animation, +Z up/-Y forward while authoring, Godot -Z
forward on export. Inputs and original user models are never overwritten.
"""
import argparse
import json
import math
import sys
from pathlib import Path
import bpy
from mathutils import Matrix, Quaternion, Vector

PROFILES = {
    'Tiagolas': dict(height=1.80, hip=.45, shoulder=.72, neck=.80,
                    right=(-.23,-.07,.48), left=(.23,-.07,.48)),
    'Aurora': dict(height=1.18, hip=.29, shoulder=.50, neck=.56,
                  right=(-.17,-.12,.405), left=(.17,-.12,.39)),
    'SirGura': dict(height=1.80, hip=.42, shoulder=.68, neck=.76,
                   right=(-.25,-.10,.46), left=(.25,-.10,.48)),
    'Charger': dict(height=1.85, hip=.39, shoulder=.63, neck=.71,
                   right=(-.25,-.10,.45), left=(.25,-.10,.47)),
    'Lulu': dict(height=1.75, hip=.46, shoulder=.73, neck=.81,
                right=(-.03,-.16,.46), left=(.20,-.15,.40)),
    'Teo': dict(height=1.78, hip=.40, shoulder=.66, neck=.76,
               right=(-.24,-.12,.37), left=(.23,-.12,.59)),
}
CLIPS = {'idle':2.0, 'run':.8, 'dual_attack':.7, 'cross':.7,
         'dash':.7, 'guard':.8, 'spin':.8, 'hit':.3, 'death':1.1,
         'cast':1.0, 'shoot':.8}

def normalize(meshes, height):
    points=[o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
    hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
    # Tripo single-image outputs face +X in Blender. Rotate to authoring -Y.
    transform=Matrix.Rotation(-math.pi/2,4,'Z') @ Matrix.Scale(height/(hi.z-lo.z),4) @ Matrix.Translation(Vector((-(hi.x+lo.x)/2,-(hi.y+lo.y)/2,-lo.z)))
    for obj in meshes:
        world=obj.matrix_world.copy()
        obj.parent=None
        obj.matrix_world=Matrix.Identity(4)
        obj.data.transform(transform @ world)
        obj.data.update()

def skeleton(name, p):
    h=p['height']; hip=p['hip']; shoulder=p['shoulder']; neck=p['neck']
    bpy.ops.object.armature_add()
    rig=bpy.context.object; rig.name=name+'Rig'
    bpy.ops.object.mode_set(mode='EDIT')
    rig.data.edit_bones.remove(rig.data.edit_bones[0])
    coordinates={
        'Hips':((0,0,hip),(0,0,hip+.075),None),
        'Spine':((0,0,hip+.075),(0,0,shoulder-.055),'Hips'),
        'Spine2':((0,0,shoulder-.055),(0,0,neck),'Spine'),
        'Head':((0,0,neck),(0,0,.95),'Spine2'),
    }
    for side,sign in [('Left',1),('Right',-1)]:
        wrist=p[side.lower()]
        arm=(sign*(.135 if name!='Aurora' else .115),0,shoulder)
        elbow=((arm[0]+wrist[0])*.5,-.035,(shoulder+wrist[2])*.5)
        coordinates.update({
            side+'UpLeg':((sign*.078,0,hip),(sign*.09,0,hip*.51), 'Hips'),
            side+'Leg':((sign*.09,0,hip*.51),(sign*.10,0,.065),side+'UpLeg'),
            side+'Foot':((sign*.10,0,.065),(sign*.10,-.105,.035),side+'Leg'),
            side+'Arm':(arm,elbow,'Spine2'),
            side+'ForeArm':(elbow,wrist,side+'Arm'),
            side+'Hand':(wrist,(wrist[0],wrist[1]-.065,wrist[2]),side+'ForeArm'),
        })
    for key,(head,tail,parent) in coordinates.items():
        bone=rig.data.edit_bones.new(key)
        bone.head=Vector(head)*h; bone.tail=Vector(tail)*h
        if parent: bone.parent=rig.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig

def distance(p,a,b):
    ab=b-a; t=max(0,min(1,(p-a).dot(ab)/max(ab.length_squared,1e-9)))
    return (p-a-ab*t).length

def rigid_gear(name, p):
    x,y,z=p
    # Compact geometric masks in authoring space. Hand, weapon, shield and tank
    # vertices use a rigid transform; skin between joints uses smooth weights.
    if name=='Aurora':
        staff=Vector((-.075,-.18,.12)); top=Vector((-.205,-.18,.56))
        if distance(p,staff,top)<.031 or (p-top).length<.071:
            return 'RightHand'
        if x>.105 and y<-.085 and .27<z<.48:return 'LeftHand'
    if name in ('SirGura','Charger'):
        if x>.16 and y<-.04 and .25<z<.62:return 'LeftHand'
        if x<-.20 and z<.53:return 'RightHand'
    if name=='Tiagolas' and abs(x)>.19 and z<.48:
        return 'LeftHand' if x>0 else 'RightHand'
    if name=='Lulu':
        if x>.18 and y<-.07:return 'LeftHand'
        if y>.095 and z>.45:return 'Spine2' # quiver
    if name=='Teo':
        if y>.07 and z>.40:return 'Spine2' # rigid backpack
        if x<-.18 and z<.43:return 'RightHand'
        if x>.17 and z>.49:return 'LeftHand'
    return None

def skin(mesh, rig, name, profile):
    height=profile['height']; neck=profile['neck']; hip=profile['hip']; shoulder=profile['shoulder']
    for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
    for v in mesh.data.vertices:
        p=v.co/height; x,y,z=p; side='Left' if x>0 else 'Right'
        rigid=rigid_gear(name,p)
        if rigid: choices=[(rigid,1)]
        elif z>neck-.012: choices=[('Head',1)]
        elif z<.115: choices=[(side+'Foot',1)]
        elif z<hip and abs(x)<.18 and (name!='Aurora' or z<.17):
            keys=[side+'UpLeg',side+'Leg']
            choices=[(key,1/(distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*.028)**4) for key in keys]
        elif abs(x)<.12 or (name=='Aurora' and z<.32):
            keys=['Hips','Spine','Spine2']
            choices=[(key,1/(distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*.03)**4) for key in keys]
        else:
            keys=[side+'Arm',side+'ForeArm',side+'Hand','Spine2']
            candidates=sorted(((key,distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)) for key in keys),key=lambda item:item[1])
            choices=[(key,1/(d+height*.025)**5) for key,d in candidates[:2]]
        total=sum(w for _,w in choices)
        for key,w in choices:mesh.vertex_groups[key].add([v.index],w/total,'REPLACE')
    mod=mesh.modifiers.new('Unified humanoid skin','ARMATURE'); mod.object=rig
    mesh.parent=rig; mesh.matrix_parent_inverse=rig.matrix_world.inverted()

def animate(rig,name,height):
    def pose(key,axis,degrees):
        b=rig.pose.bones[key]; rest=b.bone.matrix_local.to_quaternion()
        b.rotation_quaternion=b.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis),math.radians(degrees)) @ rest
    def swing(t,peak):
        # Anticipation, sharp contact, then controlled recovery. Peak is in seconds.
        seconds=t*.7
        if seconds<peak:return -12+(seconds/peak)*62
        return 50*max(0,1-(seconds-peak)/(.7-peak))**2
    rig.animation_data_create()
    for clip,duration in CLIPS.items():
        action=bpy.data.actions.new(clip);rig.animation_data.action=action
        count=round(duration*30)
        for frame in range(count+1):
            t=frame/count;wave=math.sin(t*math.tau);pulse=math.sin(t*math.pi);bob=0
            for b in rig.pose.bones:
                b.rotation_mode='QUATERNION';b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0)
            if clip=='idle':
                pose('Spine2',(1,0,0),wave*.8);pose('Head',(0,0,1),wave*.6);bob=wave*.0015
            elif clip in ('run','dash'):
                stride=16 if name=='Aurora' else 23
                for side,sign in [('Left',1),('Right',-1)]:
                    pose(side+'UpLeg',(1,0,0),wave*sign*stride)
                    pose(side+'Leg',(1,0,0),max(0,-wave*sign)*29)
                    pose(side+'Arm',(1,0,0),wave*sign*-5)
                pose('Spine2',(1,0,0),6 if clip=='dash' else 3)
                bob=.006*(1-math.cos(t*math.tau*2))
            elif clip=='dual_attack':
                if name=='Tiagolas':
                    pose('RightArm',(1,0,0),-swing(t,.12))
                    pose('LeftArm',(1,0,0),-swing(t,.30))
                    pose('Spine2',(0,0,1),math.sin(t*math.tau)*7)
                elif name in ('Aurora','Charger'):
                    pose('RightArm',(1,0,0),-pulse*25);pose('Spine2',(0,0,1),pulse*5)
                elif name in ('Lulu','Teo'):
                    pose('RightForeArm',(1,0,0),-pulse*9);pose('Spine2',(1,0,0),pulse*4)
                else:
                    pose('RightArm',(1,0,0),-swing(t,.16));pose('Spine2',(0,0,1),pulse*9)
            elif clip=='cross':
                pose('RightArm',(1,0,0),-pulse*42);pose('LeftArm',(1,0,0),-pulse*36)
                pose('RightForeArm',(0,0,1),-pulse*12);pose('LeftForeArm',(0,0,1),pulse*12)
                pose('Spine2',(1,0,0),pulse*5)
            elif clip in ('cast','guard'):
                pose('LeftArm',(1,0,0),-pulse*(28 if clip=='guard' else 14))
                pose('RightArm',(1,0,0),-pulse*(22 if clip=='cast' else 15))
                pose('Spine2',(0,0,1),pulse*4);pose('Head',(1,0,0),pulse*-3)
            elif clip=='shoot':
                pose('RightForeArm',(1,0,0),-pulse*12)
                pose('LeftArm',(1,0,0),-pulse*4);pose('Spine2',(1,0,0),pulse*4)
            elif clip=='spin':
                pose('Hips',(0,0,1),t*360);pose('RightArm',(0,1,0),-12);pose('LeftArm',(0,1,0),12)
            elif clip=='hit':pose('Spine2',(1,0,0),pulse*-10)
            elif clip=='death':
                fall=min(1,t/.8);fall=fall*fall*(3-2*fall)
                pose('Hips',(1,0,0),-82*fall)
                # Keep the rotating hip pivot above the floor at the end of the fall.
                bob=-(PROFILES[name]['hip']-.14)*fall
            hips=rig.pose.bones['Hips']
            hips.location=hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,bob*height))
            for b in rig.pose.bones:
                b.keyframe_insert('rotation_quaternion',frame=frame,group=b.name)
                if b==hips:b.keyframe_insert('location',frame=frame,group=b.name)
        track=rig.animation_data.nla_tracks.new();track.name=clip;track.strips.new(clip,0,action)
    rig.animation_data.action=None
    for b in rig.pose.bones:b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0)

def main():
    p=argparse.ArgumentParser();p.add_argument('--source',required=True);p.add_argument('--output',required=True);p.add_argument('--heroes',nargs='+')
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
    source=Path(a.source).resolve();output=Path(a.output).resolve()
    report=[]
    heroes=a.heroes or [name for name in PROFILES if (source/(name+'-decoded.glb')).is_file()]
    if not heroes:p.error('No decoded source meshes found')
    for name in heroes:
        profile=PROFILES[name];height=profile['height']
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.preferences.filepaths.save_version=0
        bpy.context.scene.render.fps=30
        bpy.ops.import_scene.gltf(filepath=str(source/(name+'-decoded.glb')))
        meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
        normalize(meshes,height)
        rig=skeleton(name,profile)
        for mesh in meshes:skin(mesh,rig,name,profile)
        animate(rig,name,height)
        root=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(root)
        rig.parent=root;root.rotation_euler.z=math.pi
        bpy.context.scene.frame_set(0)
        bpy.ops.wm.save_as_mainfile(filepath=str(source/(name+'-animado.blend')))
        bpy.ops.object.select_all(action='DESELECT')
        for o in [root,rig,*meshes]:o.select_set(True)
        folder=output/name;folder.mkdir(parents=True,exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=str(folder/(name+'.glb')),export_format='GLB',use_selection=True,
            export_animations=True,export_animation_mode='NLA_TRACKS',export_nla_strips=True,
            export_skins=True,export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False)
        item={'hero':name,'height':height,'bones':len(rig.data.bones),'clips':list(CLIPS),'source':name+'-decoded.glb','rig':'Local Blender humanoid; procedural in-place clips'}
        report.append(item);print('UNIFIED_HERO_OK',json.dumps(item))
    (source/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')

if __name__=='__main__':main()

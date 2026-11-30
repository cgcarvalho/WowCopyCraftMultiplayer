"""Build Jefferson's editable rig and combat clips from the preserved Tripo mesh.

Blender 5.3. All animations stay in place; Encounter3D owns movement and damage.
"""
import argparse
import json
import math
import sys
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector, Quaternion

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as shared
from combat_animations import curve
from locomotion import CYCLES, DIRECTIONS, gait, planted

HEIGHT = 2.65
PROFILE = dict(height=HEIGHT, hip=.37, shoulder=.645, neck=.705,
               right=(-.285,-.12,.55), left=(.255,-.12,.565),
               right_elbow=(-.20,-.035,.575), left_elbow=(.20,-.035,.575))
CLIPS = {'idle':2.4, 'run':1.2, 'attack':.62,
         'prepare_rupture':2.0, 'rupture':.7,
         'prepare_lance':1.6, 'lance':.65,
         'prepare_channel':4.0, 'channel':.9,
         'interrupted':.65, 'hit':.3, 'death':1.3}
CLIPS.update({key:CYCLES['Jefferson'] for key in DIRECTIONS})


def colors_for_faces(mesh):
    shader = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    image = shader.inputs['Base Color'].links[0].from_node.image
    pixels = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(image.size[1], image.size[0], 4)
    uv = mesh.data.uv_layers.active.data
    colors = []
    for face in mesh.data.polygons:
        samples=[]
        for index in face.loop_indices:
            u,v=uv[index].uv
            samples.append(pixels[int(v*image.size[1])%image.size[1],int(u*image.size[0])%image.size[0],:3])
        colors.append(np.mean(samples,axis=0))
    return colors


def separate_staff(mesh):
    selected=[]
    for face,(r,g,b) in zip(mesh.data.polygons,colors_for_faces(mesh)):
        x,y,z=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/HEIGHT
        wood=r>b*1.16 and r>g*1.12
        crystal=z>.79 and x>.25 and y<-.015
        if x>.245 and (wood or crystal):selected.append(face.index)
    return shared.separate_faces(mesh,selected,'Jefferson_Staff')


def emissive_details(mesh):
    base=mesh.data.materials[0]
    for name,color in [('Eyes',(.9,.008,.004,1)),('Crystal',(.22,.012,.45,1))]:
        mat=base.copy();mat.name='Jefferson_'+name
        shader=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        shader.inputs['Emission Color'].default_value=color
        shader.inputs['Emission Strength'].default_value=1.4 if name=='Eyes' else .65
        mesh.data.materials.append(mat)
    cloth=base.copy();cloth.name='Jefferson_MatteCloth'
    shader=next(n for n in cloth.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    for link in list(shader.inputs['Metallic'].links):cloth.node_tree.links.remove(link)
    shader.inputs['Metallic'].default_value=0
    roughness=shader.inputs['Roughness']
    if roughness.is_linked:
        previous=roughness.links[0].from_socket
        minimum=cloth.node_tree.nodes.new('ShaderNodeMath');minimum.operation='MAXIMUM';minimum.inputs[1].default_value=.72
        cloth.node_tree.links.new(previous,minimum.inputs[0]);cloth.node_tree.links.new(minimum.outputs[0],roughness)
    else:roughness.default_value=max(.72,roughness.default_value)
    mesh.data.materials.append(cloth)
    for face,(r,g,b) in zip(mesh.data.polygons,colors_for_faces(mesh)):
        x,y,z=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/HEIGHT
        if .70<z<.79 and abs(x)<.12 and r>g*1.8 and r>b*1.4:face.material_index=1
        elif mesh.name=='Jefferson_Staff' and z>.79 and b>g*1.4:face.material_index=2
        elif mesh.name!='Jefferson_Staff' and z<.71 and b>r*1.04 and r>g*1.12:face.material_index=3


def skin(mesh,rig):
    for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
    def smooth(a,b,v):
        t=max(0,min(1,(v-a)/(b-a)));return t*t*(3-2*t)
    for vertex in mesh.data.vertices:
        x,y,z=vertex.co/HEIGHT
        side='Left' if x>0 else 'Right'
        weights={}
        def chain(keys,amount):
            values=[1/(shared.distance(vertex.co,rig.data.bones[k].head_local,rig.data.bones[k].tail_local)+HEIGHT*.045)**4 for k in keys]
            total=sum(values)
            for key,value in zip(keys,values):weights[key]=weights.get(key,0)+value/total*amount
        if mesh.name=='Jefferson_Staff':weights={'LeftHand':1}
        elif z>.705:weights={'Head':1}
        elif z<.14 and abs(x)<.19:chain([side+'Leg',side+'Foot'],1)
        else:
            arm=smooth(.13,.255,abs(x))*smooth(.37,.51,z)*(1-smooth(.68,.705,z))
            arm*=1-smooth(.07,.14,y)
            cloak=(1-arm)*(1-smooth(.38,.48,z))
            chain(['Hips','Spine','Spine2'],1-arm-cloak)
            chain([side+'Arm',side+'ForeArm',side+'Hand'],arm)
            cape=smooth(.08,.24,abs(x))*.55
            weights['Hips']=weights.get('Hips',0)+cloak*(1-cape)
            weights['Cape'+('L' if x>0 else 'R')]=cloak*cape
        weights=dict(sorted(weights.items(),key=lambda item:item[1],reverse=True)[:4])
        total=sum(weights.values())
        for key,value in weights.items():
            if value>1e-8:mesh.vertex_groups[key].add([vertex.index],value/total,'REPLACE')
    modifier=mesh.modifiers.new('Jefferson skin','ARMATURE');modifier.object=rig
    mesh.parent=rig;mesh.matrix_parent_inverse=rig.matrix_world.inverted()


def animate(rig):
    rig.animation_data_create()
    def rotate(key,axis,degrees):
        bone=rig.pose.bones[key];rest=bone.bone.matrix_local.to_quaternion()
        bone.rotation_quaternion=bone.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis),math.radians(degrees)) @ rest
    for clip,duration in CLIPS.items():
        action=bpy.data.actions.new(clip);rig.animation_data.action=action
        count=round(duration*30)
        for frame in range(count+1):
            t=frame/count;s=t*duration;wave=math.sin(t*math.tau);bob=0
            for bone in rig.pose.bones:
                bone.rotation_mode='QUATERNION';bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
            def x(key,keys):rotate(key,(1,0,0),curve(s,keys))
            def z(key,keys):rotate(key,(0,0,1),curve(s,keys))
            if clip=='idle':
                rotate('Spine2',(1,0,0),wave*.7);rotate('Head',(0,0,1),wave*.8)
                rotate('CapeL',(1,0,0),wave*2);rotate('CapeR',(1,0,0),-wave*2);bob=wave*.002
            elif clip in DIRECTIONS:
                for side,sign in [('Left',1),('Right',-1)]:
                    rotate(side+'Arm',(1,0,0),-wave*sign*3)
                rotate('CapeL',(1,0,0),wave*5);rotate('CapeR',(1,0,0),-wave*5)
                rotate('Spine2',(1,0,0),3)
            elif clip=='attack':
                x('RightArm',[(0,0),(.07,-22),(.16,12),(.32,5),(.62,0)])
                z('Spine2',[(0,0),(.07,-6),(.16,9),(.62,0)])
                x('LeftArm',[(0,0),(.22,-6),(.62,0)])
            elif clip.startswith('prepare_'):
                kind=clip.removeprefix('prepare_')
                lift={'rupture':-30,'lance':-14,'channel':-42}[kind]
                x('RightArm',[(0,0),(.45,lift*.8),(duration,lift)])
                x('RightForeArm',[(0,0),(.6,-12),(duration,-15)])
                x('LeftArm',[(0,0),(.6,-8 if kind=='rupture' else -18),(duration,-8 if kind=='rupture' else -18)])
                rotate('Spine2',(0,0,1),(-5 if kind=='lance' else 3)*min(1,t*4))
                if kind=='channel':
                    rotate('RightForeArm',(0,0,1),math.sin(s*9)*2*t)
                    rotate('CapeL',(1,0,0),4*t);rotate('CapeR',(1,0,0),-4*t)
            elif clip in ['rupture','lance','channel']:
                right={'rupture':-30,'lance':-14,'channel':-42}[clip]
                x('RightArm',[(0,right),(.12,18 if clip=='rupture' else -48),(.3,-10), (duration,0)])
                x('LeftArm',[(0,-8 if clip=='rupture' else -18),(.12,4 if clip=='rupture' else -25),(duration,0)])
                x('Spine2',[(0,0),(.12,7 if clip=='rupture' else -4),(duration,0)])
                z('Spine2',[(0,-5 if clip=='lance' else 3),(.18,7),(duration,0)])
                bob=-.012*math.sin(t*math.pi)
            elif clip in ['interrupted','hit']:
                strength=math.sin(t*math.pi)
                rotate('Spine2',(1,0,0),-12*strength)
                rotate('Head',(1,0,0),8*strength)
                rotate('RightArm',(0,0,1),-10*strength)
                rotate('LeftArm',(1,0,0),8*strength)
            elif clip=='death':
                f=min(1,t/.8);f=f*f*(3-2*f)
                rotate('Hips',(1,0,0),-72*f);rotate('Spine2',(1,0,0),-8*f)
                rotate('LeftLeg',(1,0,0),25*f);rotate('RightLeg',(1,0,0),18*f)
                bob=-.21*f
            if clip in DIRECTIONS:
                bob=gait(rig,'Jefferson',HEIGHT,t,clip)
            elif clip!='death':
                bob=min(0,bob)-.006*math.sin(t*math.pi)**2
                planted(rig,HEIGHT,bob)
            hips=rig.pose.bones['Hips']
            hips.location=hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,bob*HEIGHT))
            for bone in rig.pose.bones:
                bone.keyframe_insert('rotation_quaternion',frame=frame,group=bone.name)
                if bone==hips:bone.keyframe_insert('location',frame=frame,group=bone.name)
        track=rig.animation_data.nla_tracks.new();track.name=clip;track.strips.new(clip,0,action)
    rig.animation_data.action=None
    for bone in rig.pose.bones:bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--source',required=True);parser.add_argument('--output',required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    source=Path(args.source).resolve();output=Path(args.output).resolve();output.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
    bpy.context.scene.render.fps=30
    bpy.ops.import_scene.gltf(filepath=str(source/'Jefferson-decoded.glb'))
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    shared.normalize(meshes,HEIGHT);meshes[0].name='Jefferson_Body'
    meshes.append(separate_staff(meshes[0]));shared.harmonize_materials(meshes)
    shared.SOCKETS['Jefferson']=[(-.30,-.13,.55),(.31,-.12,.84)]
    rig=shared.skeleton('Jefferson',PROFILE)
    bpy.context.view_layer.objects.active=rig;bpy.ops.object.mode_set(mode='EDIT')
    for side,sign in [('L',1),('R',-1)]:
        bone=rig.data.edit_bones.new('Cape'+side);bone.head=Vector((sign*.15,.04,.36))*HEIGHT
        bone.tail=Vector((sign*.22,.04,.12))*HEIGHT;bone.parent=rig.data.edit_bones['Hips']
    bpy.ops.object.mode_set(mode='OBJECT')
    for mesh in meshes:emissive_details(mesh);skin(mesh,rig)
    animate(rig)
    root=bpy.data.objects.new('Jefferson',None);bpy.context.collection.objects.link(root)
    rig.parent=root;root.rotation_euler.z=math.pi
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source/'Jefferson-animado.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*meshes]:obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output/'Jefferson.glb'),export_format='GLB',use_selection=True,
        export_animations=True,export_animation_mode='NLA_TRACKS',export_nla_strips=True,
        export_skins=True,export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False)
    report={'height':HEIGHT,'bones':len(rig.data.bones),'clips':list(CLIPS),'triangles':sum(len(m.data.polygons) for m in meshes),'source':'Jefferson-decoded.glb'}
    (source/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('JEFFERSON_BUILD_OK',json.dumps(report))


if __name__=='__main__':main()

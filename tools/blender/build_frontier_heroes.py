"""Preserve Tripo's painted likenesses and author local humanoid rigs in Blender.

The source GLB remains intact. Rigid axe/shield/lute bindings avoid rubber props;
seam-equivalent vertices share weights. Outputs use the existing gait/IK system.
"""
import argparse
import json
import math
import sys
from pathlib import Path
import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from combat_animations import author
from locomotion import planted

PROFILES={
 'Samira':dict(height=1.72,hip=.44,shoulder=.73,neck=.78,
    right=(-.25,-.12,.45),left=(.235,-.16,.55),right_elbow=(-.19,-.04,.60),left_elbow=(.19,-.06,.64)),
 'Rafaelton':dict(height=1.78,hip=.43,shoulder=.71,neck=.77,
    right=(-.32,-.12,.50),left=(.28,-.12,.60),right_elbow=(-.22,-.04,.60),left_elbow=(.21,-.04,.65)),
}

def equipment(mesh,hero,height):
    axe=[];shield=[];lute=[]
    for face in mesh.data.polygons:
        p=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/height
        x,y,z=p
        if hero=='Samira':
            shaft=roster.distance(p,Vector((-.25,-.12,.46)),Vector((-.42,-.14,.20)))<.025
            head=x<-.19 and .12<z<.35
            if shaft or head:axe.append(face.index)
            elif x>.16 and -.32<y<-.09 and .35<z<.74:shield.append(face.index)
        elif x>.17 and y<.025 and .25<z<.72:lute.append(face.index)
    result=[]
    # Recompute polygon indices after each separation.
    for selection,name,bone in [(lute,'Lute','LeftHand'),(shield,'Shield','LeftHand'),(axe,'Axe','RightHand')]:
        if len(selection)<20:continue
        prop=roster.separate_faces(mesh,selection,hero+'_'+name);prop['rigid_bone']=bone;result.append(prop)
        if hero=='Samira' and name=='Shield':
            # Shield removal changes the indices; choose the axe on the remaining mesh.
            axe[:]=[f.index for f in mesh.data.polygons if (lambda p:p.x<-.19 and .12<p.z<.44)(sum((mesh.data.vertices[i].co for i in f.vertices),Vector())/len(f.vertices)/height)]
    return result

def skin(mesh,rig,height):
    def smooth(a,b,value):
        t=max(0,min(1,(value-a)/(b-a)));return t*t*(3-2*t)
    for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
    rigid=mesh.get('rigid_bone')
    for vertex in mesh.data.vertices:
        p=vertex.co/height;x,y,z=p;side='Left' if x>0 else 'Right'
        if rigid:weights={rigid:1.0}
        else:
            weights={}
            head=smooth(.745,.795,z)
            rear=smooth(.02,.08,y)
            arm=smooth(.14,.22,abs(x))*smooth(.40,.53,z)*(1-smooth(.73,.80,z))*(1-head)*(1-rear*.9)
            cloak=max(rear,smooth(.12,.19,abs(x))*smooth(.30,.42,z))
            leg=(1-smooth(.36,.45,z))*(1-head)*(1-arm)*(1-cloak*.95)
            def chain(keys,amount,soft=.035):
                values=[1/(roster.distance(vertex.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*soft)**4 for key in keys]
                total=sum(values)
                for key,value in zip(keys,values):weights[key]=weights.get(key,0)+amount*value/total
            chain(['Hips','Spine','Spine2'],max(0,1-head-arm-leg),.05)
            chain([side+'Arm',side+'ForeArm',side+'Hand'],arm,.022)
            chain([side+'UpLeg',side+'Leg',side+'Foot'],leg,.025)
            weights['Head']=head
        total=sum(weights.values())
        for name,value in weights.items():
            if value>1e-8:mesh.vertex_groups[name].add([vertex.index],value/total,'REPLACE')
    modifier=mesh.modifiers.new('Continuous humanoid skin','ARMATURE');modifier.object=rig
    mesh.parent=rig;mesh.matrix_parent_inverse=rig.matrix_world.inverted()

def weld(meshes):
    shared={}
    for mesh in meshes:
        for vertex in mesh.data.vertices:shared.setdefault(tuple(round(float(v),6) for v in vertex.co),[]).append((mesh,vertex.index))
    for entries in shared.values():
        if len(entries)<2:continue
        rigid=next((mesh.get('rigid_bone') for mesh,_ in entries if mesh.get('rigid_bone')),None)
        weights={rigid:1.0} if rigid else {}
        if not rigid:
            for mesh,index in entries:
                for group in mesh.data.vertices[index].groups:
                    name=mesh.vertex_groups[group.group].name;weights[name]=weights.get(name,0)+group.weight/len(entries)
        total=sum(weights.values())
        for mesh,index in entries:
            for group in mesh.vertex_groups:group.remove([index])
            for name,value in weights.items():mesh.vertex_groups[name].add([index],value/total,'REPLACE')

def combat(rig,hero,height):
    template='SirGura' if hero=='Samira' else 'Gandalfalo'
    clips=author(rig,template,height)
    definitions={'Samira':{'cleave':.55,'throw_axe':.65,'war_cry':.85,'incursion':.92,'shield_strike':.55,'shield_wall':2.,'oath':.85,'prepare_cleave':.25,'prepare_incursion':.4,'prepare_oath':.5},
                 'Rafaelton':{'lute_note':.65,'lute_chord':.7,'crescendo':.8,'encore':1.,'solo':2.5,'attack':.72,'prepare_lute_note':.8,'prepare_crescendo':1.,'prepare_encore':1.}}
    for name,duration in definitions[hero].items():
        # Replace matching template tracks rather than adding duplicate names.
        for track in list(rig.animation_data.nla_tracks):
            if track.name==name:rig.animation_data.nla_tracks.remove(track)
        action=bpy.data.actions.new(name);rig.animation_data.action=action
        count=round(duration*30)
        for frame in range(count+1):
            t=frame/count;wave=math.sin(t*math.pi);strike=math.sin(min(1,t*3)*math.pi)
            for bone in rig.pose.bones:
                bone.rotation_mode='QUATERNION';bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
            def rotate(key,axis,degrees):
                bone=rig.pose.bones[key];rest=bone.bone.matrix_local.to_quaternion()
                bone.rotation_quaternion=bone.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis),math.radians(degrees)) @ rest
            def x(key,value):rotate(key,(1,0,0),value)
            def z(key,value):rotate(key,(0,0,1),value)
            if name.startswith('prepare_'):
                hold=min(1,t*2);x('RightArm',(-12 if hero=='Samira' else -18)*hold)
                x('LeftArm',(-15 if hero=='Samira' else -8)*hold);x('Spine2',3*hold)
                if hero=='Rafaelton':z('RightArm',20*hold);x('RightForeArm',-20*hold)
            elif hero=='Samira':
                if name in ['cleave','throw_axe','incursion']:
                    hit=math.sin(t*math.pi*4) if name=='incursion' else strike
                    x('RightArm',-55*hit);z('Spine2',12*hit);x('LeftArm',-12*wave)
                    x('RightForeArm',-16*wave)
                elif name=='shield_strike':
                    x('LeftArm',-38*strike);x('LeftForeArm',-12*strike);x('Spine2',6*strike)
                elif name=='shield_wall':
                    hold=min(1,t*8)*min(1,(1-t)*8)
                    x('LeftArm',-32*hold);x('LeftForeArm',-14*hold);x('Spine2',4*hold)
                else:
                    x('RightArm',-65*wave);x('LeftArm',-20*wave);z('Spine2',3*wave)
            else:
                strum=math.sin(t*math.tau*(5 if name=='solo' else 2))*wave
                x('LeftArm',-8*wave);z('LeftForeArm',-5*wave)
                z('RightArm',32*wave);x('RightForeArm',-28*wave);z('RightHand',12*strum)
                if name in ['crescendo','encore']:
                    x('RightArm',-35*wave);z('RightArm',-12*wave)
                z('Spine2',3*wave);x('Head',-2*wave)
            bob=.16*math.sin(min(1,t/.5)*math.pi) if name=='incursion' else -.009*wave*wave
            planted(rig,height,bob)
            hips=rig.pose.bones['Hips'];hips.location=hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,bob*height))
            for bone in rig.pose.bones:
                bone.keyframe_insert('rotation_quaternion',frame=frame,group=bone.name)
                if bone==hips:bone.keyframe_insert('location',frame=frame,group=bone.name)
        track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action)
        if name not in clips:clips.append(name)
    rig.animation_data.action=None
    for bone in rig.pose.bones:bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
    return clips

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--hero',required=True,choices=PROFILES);parser.add_argument('--source',required=True);parser.add_argument('--output',required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:]);source=Path(args.source).resolve();output=Path(args.output).resolve();hero=args.hero;p=PROFILES[hero];height=p['height']
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0;bpy.context.scene.render.fps=30
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes=[obj for obj in bpy.context.scene.objects if obj.type=='MESH'];roster.normalize(meshes,height)
    original_faces=sum(len(obj.data.polygons) for obj in meshes)
    # Keep the high quality source, but avoid shipping millions of triangles per hero.
    for mesh in meshes:
        if len(mesh.data.polygons)>80000:
            bpy.context.view_layer.objects.active=mesh
            decimate=mesh.modifiers.new('Gameplay triangle budget','DECIMATE');decimate.ratio=70000/len(mesh.data.polygons);decimate.use_collapse_triangulate=True
            bpy.ops.object.modifier_apply(modifier=decimate.name)
    props=equipment(meshes[0],hero,height);meshes+=props;roster.harmonize_materials(meshes)
    roster.SOCKETS[hero]=[p['right'],p['left']]
    rig=roster.skeleton(hero,p)
    for mesh in meshes:skin(mesh,rig,height)
    weld(meshes);clips=combat(rig,hero,height)
    root=bpy.data.objects.new(hero,None);bpy.context.collection.objects.link(root);rig.parent=root;root.rotation_euler.z=math.pi
    output.parent.mkdir(parents=True,exist_ok=True);bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source.parent/(hero+'-animated.blend')))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*meshes]:obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',use_selection=True,export_animations=True,
        export_animation_mode='NLA_TRACKS',export_nla_strips=True,export_skins=True,export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False)
    report={'hero':hero,'height':height,'source':source.name,'source_faces':original_faces,'runtime_faces':sum(len(o.data.polygons) for o in meshes),'bones':len(rig.data.bones),'clips':clips,'rigid_props':[o.name for o in props]}
    (source.parent/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8');print('FRONTIER_BUILD_OK',json.dumps(report))

if __name__=='__main__':main()

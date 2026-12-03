"""Build the Matilha companion from preserved Tripo geometry; Blender 5.3."""
import argparse,json,math,sys
from pathlib import Path
import bpy
from mathutils import Vector,Quaternion
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_unified_roster as roster

def smooth(a,b,value):
    t=max(0,min(1,(value-a)/(b-a)));return t*t*(3-2*t)

def main():
    p=argparse.ArgumentParser();p.add_argument('--source',required=True);p.add_argument('--output',required=True)
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);source=Path(a.source).resolve();out=Path(a.output).resolve();out.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
    bpy.ops.import_scene.gltf(filepath=str(source));meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    height=.90;roster.normalize(meshes,height);roster.harmonize_materials(meshes)
    bpy.ops.object.armature_add();rig=bpy.context.object;rig.name='PackWolfRig';bpy.ops.object.mode_set(mode='EDIT')
    rig.data.edit_bones.remove(rig.data.edit_bones[0])
    coords={'Root':((0,.18,.46),(0,.18,.54),None),'Spine':((0,.23,.48),(0,-.15,.55),'Root'),
        'Chest':((0,-.15,.55),(0,-.30,.68),'Spine'),'Head':((0,-.30,.68),(0,-.55,.72),'Chest'),
        'Tail':((0,.38,.48),(0,.58,.30),'Root'),'TailTip':((0,.58,.30),(0,.70,.22),'Tail')}
    for name,y in [('Front',-.25),('Back',.28)]:
        for side,sign in [('L',1),('R',-1)]:
            key=name+side;x=sign*.13
            coords[key+'Upper']=((x,y,.47),(x,y+(.035 if name=='Back' else .015),.25),'Chest' if name=='Front' else 'Root')
            coords[key+'Lower']=(coords[key+'Upper'][1],(x,y,.065),key+'Upper')
            coords[key+'Paw']=((x,y,.065),(x,y-.11,.035),key+'Lower')
    for name,(head,tail,parent) in coords.items():
        b=rig.data.edit_bones.new(name);b.head=Vector(head)*height;b.tail=Vector(tail)*height
        if parent:b.parent=rig.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for mesh in meshes:
        for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
        for v in mesh.data.vertices:
            x,y,z=v.co/height;side='L' if x>0 else 'R';name='Front' if y<0 else 'Back';result={}
            def chain(keys,amount):
                values=[1/(roster.distance(v.co,rig.data.bones[k].head_local,rig.data.bones[k].tail_local)+height*.035)**4 for k in keys]
                for key,w in zip(keys,values):result[key]=result.get(key,0)+amount*w/sum(values)
            tail=smooth(.38,.49,y)
            head=max(smooth(.65,.78,z),1-smooth(-.44,-.29,y))*(1-tail)
            leg=(1-smooth(.29,.47,z))*smooth(.045,.10,abs(x))*(1-tail)*(1-head)
            chain(['Root','Spine','Chest'],max(0,1-head-leg-tail))
            chain([name+side+'Upper',name+side+'Lower',name+side+'Paw'],leg)
            chain(['Tail','TailTip'],tail)
            result['Head']=head
            weights=sorted(result.items(),key=lambda item:item[1],reverse=True)[:4];total=sum(w for _,w in weights)
            for key,w in weights:
                if w>0:mesh.vertex_groups[key].add([v.index],w/total,'REPLACE')
        modifier=mesh.modifiers.new('Quadruped skin','ARMATURE');modifier.object=rig;mesh.parent=rig
    rig.animation_data_create();bpy.context.scene.render.fps=30
    for clip,duration in [('idle',2.0),('run',.5),('attack',.55),('howl',1.2)]:
        action=bpy.data.actions.new(clip);rig.animation_data.action=action
        count=round(duration*30)
        def rotate(key,axis,degrees):
            bone=rig.pose.bones[key];rest=bone.bone.matrix_local.to_quaternion()
            bone.rotation_quaternion=bone.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis),math.radians(degrees)) @ rest
        for frame in range(count+1):
            t=frame/count;wave=math.sin(t*math.tau)
            for bone in rig.pose.bones:bone.rotation_mode='QUATERNION';bone.rotation_quaternion=(1,0,0,0);bone.location=(0,0,0)
            rotate('Tail',(0,0,1),wave*(13 if clip=='idle' else 7))
            if clip=='idle':rotate('Head',(1,0,0),wave*1.2)
            elif clip=='run':
                for name in ['Front','Back']:
                    for side in ['L','R']:
                        phase=t+(.5 if (name=='Front')!=(side=='L') else 0);stride=math.sin(phase*math.tau)
                        rotate(name+side+'Upper',(1,0,0),stride*35)
                        rotate(name+side+'Lower',(1,0,0),max(0,-stride)*-38)
                        rotate(name+side+'Paw',(1,0,0),-stride*10)
                rotate('Spine',(1,0,0),wave*2);rotate('Head',(1,0,0),wave*-2)
            elif clip=='attack':
                pulse=math.sin(t*math.pi)
                rotate('Chest',(1,0,0),pulse*9);rotate('Head',(1,0,0),pulse*12)
            else:rotate('Head',(1,0,0),-math.sin(t*math.pi)*28)
            for bone in rig.pose.bones:bone.keyframe_insert('rotation_quaternion',frame=frame,group=bone.name)
        track=rig.animation_data.nla_tracks.new();track.name=clip;track.strips.new(clip,0,action)
    rig.animation_data.action=None
    for bone in rig.pose.bones:bone.rotation_quaternion=(1,0,0,0)
    root=bpy.data.objects.new('PackWolf',None);bpy.context.collection.objects.link(root);rig.parent=root;root.rotation_euler.z=math.pi
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source.parent/'PackWolf-animado.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*meshes]:obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_animations=True,
        export_animation_mode='NLA_TRACKS',export_nla_strips=True,export_skins=True,export_force_sampling=True,export_frame_range=False)
    report={'height':height,'bones':len(rig.data.bones),'clips':['idle','run','attack','howl'],'source':source.name}
    (source.parent/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf8');print('PACK_WOLF_BUILD_OK',json.dumps(report))

if __name__=='__main__':main()

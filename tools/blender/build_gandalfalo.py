"""Rig the approved Sábio Errante mesh without changing its painted textures.

Keep the original Tripo GLB intact. Staff, hat, glasses and beard have rigid
bindings; coincident UV vertices share weights so spell poses cannot tear seams.
"""
import argparse
import json
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from combat_animations import author

HEIGHT = 1.80
PROFILE = dict(height=HEIGHT, hip=.39, shoulder=.64, neck=.68,
               right=(-.245,-.145,.565), left=(.24,-.13,.55),
               right_elbow=(-.19,-.015,.54), left_elbow=(.21,-.015,.52))


def staff_selection(mesh):
    selected=[]
    # The pole leans slightly left near the crystal. Its lower half is well
    # outside the boots/robe, and its crown stays clear of the wizard's hat.
    start=Vector((-.215,-.15,.015));end=Vector((-.258,-.14,.91))
    for face in mesh.data.polygons:
        p=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/HEIGHT
        pole=roster.distance(p,start,end)<.035 and p.x<-.19
        crown=((p.x+.258)/.068)**2+((p.z-.865)/.12)**2<1 and p.y<-.07
        if pole or crown:selected.append(face.index)
    return roster.separate_faces(mesh,selected,'Gandalfalo_Staff')


def skin(mesh,rig):
    def smooth(a,b,v):
        t=max(0,min(1,(v-a)/(b-a)));return t*t*(3-2*t)
    for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
    for v in mesh.data.vertices:
        p=v.co/HEIGHT;x,y,z=p;side='Left' if x>0 else 'Right'
        if mesh.name=='Gandalfalo_Staff':weights=[('RightHand',1)]
        else:
            result={}
            def chain(keys,amount,soft=.035):
                values=[1/(roster.distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+HEIGHT*soft)**4 for key in keys]
                total=sum(values)
                for key,w in zip(keys,values):result[key]=result.get(key,0)+amount*w/total
            beard=smooth(.58,.65,z)*(1-smooth(.085,.125,abs(x)))*smooth(.0,.045,-y)
            head=max(smooth(.645,.685,z),beard)
            arm=smooth(.135,.22,abs(x))*smooth(.405,.51,z)*(1-smooth(.005,.07,y))*(1-head)
            # Robe and cape hems follow the pelvis continuously. Only the boots
            # and exposed lower legs follow the running leg chains.
            cloak=smooth(.025,.065,y)*smooth(.115,.155,z)
            side_hem=smooth(.15,.20,abs(x))*smooth(.11,.15,z)
            front_hem=smooth(.075,.12,-y)*smooth(.145,.195,z)
            leg=(1-smooth(.13,.205,z))*(1-head)*(1-arm)*(1-max(cloak,side_hem,front_hem))
            chain(['Hips','Spine','Spine2'],max(0,1-head-arm-leg),.045)
            chain([side+'Arm',side+'ForeArm',side+'Hand'],arm,.025)
            chain([side+'UpLeg',side+'Leg',side+'Foot'],leg,.025)
            result['Head']=head
            weights=[(key,w) for key,w in result.items() if w>1e-8]
        total=sum(w for _,w in weights)
        for key,w in weights:mesh.vertex_groups[key].add([v.index],w/total,'REPLACE')
    modifier=mesh.modifiers.new('Gandalfalo humanoid skin','ARMATURE');modifier.object=rig
    mesh.parent=rig;mesh.matrix_parent_inverse=rig.matrix_world.inverted()


def weld_weights(meshes):
    shared={}
    for mesh in meshes:
        for vertex in mesh.data.vertices:
            key=tuple(round(float(v),6) for v in vertex.co)
            shared.setdefault(key,[]).append((mesh,vertex.index))
    for entries in shared.values():
        if len(entries)<2:continue
        weights={}
        if any(mesh.name=='Gandalfalo_Staff' for mesh,_ in entries):weights={'RightHand':1}
        else:
            for mesh,index in entries:
                for group in mesh.data.vertices[index].groups:
                    name=mesh.vertex_groups[group.group].name
                    weights[name]=weights.get(name,0)+group.weight/len(entries)
        total=sum(weights.values())
        for mesh,index in entries:
            for group in mesh.vertex_groups:group.remove([index])
            for name,w in weights.items():mesh.vertex_groups[name].add([index],w/total,'REPLACE')


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--source',required=True);parser.add_argument('--output',required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    source=Path(args.source).resolve();output=Path(args.output).resolve();output.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0;bpy.context.scene.render.fps=30
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    roster.normalize(meshes,HEIGHT)
    meshes.append(staff_selection(meshes[0]))
    roster.harmonize_materials(meshes)
    roster.SOCKETS['Gandalfalo']=[(-.258,-.14,.92),(.27,-.15,.57)]
    rig=roster.skeleton('Gandalfalo',PROFILE)
    for mesh in meshes:skin(mesh,rig)
    weld_weights(meshes)
    clips=author(rig,'Gandalfalo',HEIGHT)
    root=bpy.data.objects.new('Gandalfalo',None);bpy.context.collection.objects.link(root)
    rig.parent=root;root.rotation_euler.z=math.pi
    bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source.parent/'Gandalfalo-animado.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*meshes]:obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',use_selection=True,
        export_animations=True,export_animation_mode='NLA_TRACKS',export_nla_strips=True,
        export_skins=True,export_force_sampling=True,export_frame_range=False,export_cameras=False,export_lights=False)
    report={'hero':'Gandalfalo','height':HEIGHT,'bones':len(rig.data.bones),'clips':clips,
            'source':source.name,'rig':'Local Blender humanoid with rigid staff and welded seams'}
    (source.parent/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('GANDALFALO_BUILD_OK',json.dumps(report))


if __name__=='__main__':main()

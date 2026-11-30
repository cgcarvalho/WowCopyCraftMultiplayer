"""Local armored construct for Coliseum waves; no human face or reused portrait."""
import argparse
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_arenas as kit
import build_unified_roster as shared
from combat_animations import author

def main():
    p=argparse.ArgumentParser();p.add_argument('--source',required=True);p.add_argument('--output',required=True)
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);source=Path(a.source).resolve();out=Path(a.output).resolve()
    source.mkdir(parents=True,exist_ok=True);out.mkdir(parents=True,exist_ok=True);(source/'.gdignore').write_text('')
    kit.setup('coliseum');bpy.context.scene.render.fps=30
    kit.material('bronze','9e7245',.48,.65);kit.material('joint','252b34',.9)
    kit.material('visor','f8aa56',.55,0,.9)
    profile=shared.PROFILES['SirGura'].copy();h=profile['height']
    shared.SOCKETS['BronzeGladiator']=shared.SOCKETS['SirGura']
    rig=shared.skeleton('BronzeGladiator',profile)
    parts=[]
    def bind(obj,bone):
        group=obj.vertex_groups.new(name=bone);group.add(list(range(len(obj.data.vertices))),1,'REPLACE')
        parts.append(obj);return obj
    bind(kit.orb((0,1.12,0),.34,'bronze',(1,.95,.57),'Breastplate'),'Spine2')
    bind(kit.box((0,.91,.01),(.47,.25,.29),'joint',.07),'Spine')
    bind(kit.box((0,.79,.015),(.51,.16,.34),'bronze',.05),'Hips')
    bind(kit.orb((0,1.57,0),.20,'bronze',(1,1.12,.90),'Closed helmet'),'Head')
    bind(kit.box((0,1.57,.175),(.31,.09,.045),'joint',.015,'Visor slit'),'Head')
    for x in [-.095,.095]:bind(kit.box((x,1.58,.202),(.09,.025,.018),'visor',.004),'Head')
    bind(kit.box((0,1.8,.015),(.08,.19,.30),'cloth',.02,'Helmet crest'),'Head')
    for side,sign in [('Left',1),('Right',-1)]:
        for name,radius in [('UpLeg',.11),('Leg',.09),('Arm',.10),('ForeArm',.095)]:
            bone=rig.data.bones[side+name];start=bone.head_local;end=bone.tail_local
            bpy.ops.mesh.primitive_cone_add(vertices=8,radius1=radius,radius2=radius*.82,depth=(end-start).length*.85,location=(start+end)*.5)
            obj=bpy.context.object;obj.rotation_euler=(end-start).to_track_quat('Z','Y').to_euler()
            bind(kit.finish(obj,side+' '+name,'bronze',.025),side+name)
        shoulder=rig.data.bones[side+'Arm'].head_local
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.22,location=shoulder)
        obj=bpy.context.object;obj.scale=(1,.9,.65);bind(kit.finish(obj,'Layered pauldron','bronze'),side+'Arm')
        hand=rig.data.bones[side+'Hand'].head_local
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.115,location=hand)
        bind(kit.finish(bpy.context.object,'Articulated gauntlet','bronze'),side+'Hand')
        bind(kit.box((sign*.18,.12,.10),(.25,.24,.42),'bronze',.055,'Heavy boot'),side+'Foot')
        bind(kit.orb((sign*.17,.40,0),.10,'joint',name='Knee hinge'),side+'Leg')
    hand=rig.data.bones['RightHand'].head_local
    x,y,z=hand
    # Kit coordinates are Godot axes; convert the authoring hand position back.
    grip=(x,z,-y)
    bind(kit.cyl((grip[0],grip[1]+.05,grip[2]),.045,.22,'joint',8),'RightHand')
    bind(kit.box((grip[0],grip[1]+.17,grip[2]),(.32,.055,.085),'gold',.015),'RightHand')
    bind(kit.cyl((grip[0],grip[1]+.46,grip[2]),.075,.53,'metal',4,.015),'RightHand')
    hand=rig.data.bones['LeftHand'].head_local
    shield=kit.orb((hand.x,hand.z,-hand.y+.04),.32,'bronze',(1,1.12,.19),'Round bronze shield')
    bind(shield,'LeftHand')
    bind(kit.orb((hand.x,hand.z,-hand.y+.11),.11,'gold',(1,1,.55),'Shield boss'),'LeftHand')
    for obj in parts:
        mod=obj.modifiers.new('Armored construct rig','ARMATURE');mod.object=rig;obj.parent=rig
    author(rig,'SirGura',h)
    root=bpy.data.objects.new('BronzeGladiator',None);bpy.context.collection.objects.link(root);rig.parent=root;root.rotation_euler.z=math.pi
    bpy.context.preferences.filepaths.save_version=0;bpy.context.scene.frame_set(0)
    bpy.ops.wm.save_as_mainfile(filepath=str(source/'BronzeGladiator.blend'))
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root,rig,*parts]:obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/'BronzeGladiator.glb'),export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_force_sampling=True,export_frame_range=False)
    print('BRONZE_GLADIATOR_BUILD_OK')

if __name__=='__main__':main()

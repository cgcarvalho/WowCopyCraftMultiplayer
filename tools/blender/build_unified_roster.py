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
import numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, str(Path(__file__).resolve().parent))
from combat_animations import author as animate

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from asset_pipeline.profiles import load_profiles

PROFILES = {
    'Tiagolas': dict(hip=.46, shoulder=.74, neck=.79,
                    right=(-.175,-.16,.53), left=(.175,-.16,.53)),
    'Aurora': dict(hip=.29, shoulder=.50, neck=.56,
                  right=(-.17,-.12,.405), left=(.17,-.12,.39)),
    'SirGura': dict(hip=.42, shoulder=.73, neck=.79,
                   right=(-.22,-.16,.56), left=(.18,-.14,.56)),
    'Charger': dict(hip=.42, shoulder=.71, neck=.77,
                   right=(-.20,-.16,.56), left=(.18,-.14,.54)),
    'Lulu': dict(hip=.46, shoulder=.75, neck=.78,
                right=(-.015,-.14,.60), left=(.15,-.14,.53),
                right_elbow=(-.14,-.04,.65), left_elbow=(.12,-.02,.64)),
    'Teo': dict(hip=.42, shoulder=.71, neck=.78,
               right=(-.20,-.16,.43), left=(.22,-.10,.66)),
}
SOCKETS = {
    'Tiagolas': [(-.29,-.17,.81),(.28,-.15,.85)],
    'Aurora': [(-.205,-.18,.56),(.17,-.12,.39)],
    'SirGura': [(-.30,-.17,.99),(.18,-.14,.56)],
    'Charger': [(-.23,-.13,.82),(.18,-.14,.54)],
    'Lulu': [(.218,-.15,.49),(.158,-.11,.53)],
    'Teo': [(-.26,-.21,.27),(.22,-.10,.73)],
}
for _hero,_profile in PROFILES.items():_profile['height']=load_profiles()['models'][_hero]['height']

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

def harmonize_materials(meshes):
    """Keep painted metal readable under the same arena lighting as skin/leather."""
    materials={slot.material for mesh in meshes for slot in mesh.material_slots if slot.material}
    for material in materials:
        if not material.use_nodes:continue
        tree=material.node_tree
        shader=next((n for n in tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not shader:continue
        metallic=shader.inputs['Metallic']
        if metallic.is_linked:
            previous=metallic.links[0].from_socket
            multiply=tree.nodes.new('ShaderNodeMath');multiply.operation='MULTIPLY'
            multiply.inputs[1].default_value=.50
            tree.links.new(previous,multiply.inputs[0])
            tree.links.new(multiply.outputs[0],metallic)
        else:metallic.default_value*=.50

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
        elbow=p.get(side.lower()+'_elbow',((arm[0]+wrist[0])*.5,-.035,(shoulder+wrist[2])*.5))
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
    for index,point in enumerate(SOCKETS[name]):
        bone=rig.data.edit_bones.new('WeaponR' if index==0 else 'WeaponL')
        bone.head=Vector(point)*h;bone.tail=bone.head+Vector((0,0,.025*h))
        bone.parent=rig.data.edit_bones['LeftHand' if index==1 or name=='Lulu' else 'RightHand']
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig

def distance(p,a,b):
    ab=b-a; t=max(0,min(1,(p-a).dot(ab)/max(ab.length_squared,1e-9)))
    return (p-a-ab*t).length

def separate_staff(mesh,height):
    """Cut the fused staff/robe seam before rigging, preserving UVs and materials."""
    shader=next(n for n in mesh.data.materials[0].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    image=shader.inputs['Base Color'].links[0].from_node.image
    pixels=np.empty(len(image.pixels),dtype=np.float32);image.pixels.foreach_get(pixels)
    pixels=pixels.reshape(image.size[1],image.size[0],4)
    uv=mesh.data.uv_layers.active.data
    start=Vector((-.075,-.175,.12));end=Vector((-.205,-.18,.56))
    selected=[]
    for face in mesh.data.polygons:
        center=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/height
        color=np.zeros(3)
        for loop_index in face.loop_indices:
            u,v=uv[loop_index].uv
            color+=pixels[int(v*image.size[1])%image.size[1],int(u*image.size[0])%image.size[0],:3]
        color/=len(face.loop_indices)
        orb=(center-end).length<.073
        shaft=distance(center,start,end)<.024 and color[0]>color[2]*1.06
        if orb or shaft:selected.append(face.index)
    if len(selected)<80:raise RuntimeError('Aurora staff selection is incomplete')
    return separate_faces(mesh,selected,'Aurora_Staff')

def separate_faces(mesh,selected,name):
    if len(selected)<20:raise RuntimeError(name+': equipment selection is incomplete')
    bpy.ops.object.select_all(action='DESELECT')
    mesh.select_set(True);bpy.context.view_layer.objects.active=mesh
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='DESELECT');bpy.ops.object.mode_set(mode='OBJECT')
    for index in selected:mesh.data.polygons[index].select=True
    before=set(bpy.context.scene.objects)
    bpy.context.tool_settings.mesh_select_mode=(False,False,True)
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.separate(type='SELECTED');bpy.ops.object.mode_set(mode='OBJECT')
    staff=next(o for o in bpy.context.scene.objects if o not in before and o.type=='MESH')
    staff.name=name
    print('RIGID_PROP_FACES',name,len(selected))
    return staff

def separate_equipment(mesh,hero,height):
    selected=[]
    bow=[Vector(c) for c in [(-.008,-.056,.31),(.10,-.075,.40),(.158,-.11,.53),(.185,-.105,.64),(.122,-.075,.847)]]
    for face in mesh.data.polygons:
        p=sum((mesh.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)/height
        x,y,z=p
        if hero=='Aurora':
            inside=((x-.18)/.085)**2+((z-.375)/.12)**2<1 and y<-.115
        elif hero=='Lulu':
            curve_distance=min(distance(p,a,b) for a,b in zip(bow,bow[1:]))
            string_distance=distance(p,bow[0],bow[-1])
            arrow_distance=distance(p,Vector((-.02,-.12,.60)),Vector((.23,-.12,.49)))
            inside=curve_distance<.033 or string_distance<.012 or arrow_distance<.023
            inside=inside and y<-.045 and not (z>.77 and x<.09)
        else:
            inside=((x<-.17 and y<-.09) or (x<-.14 and y<-.16)) and .23<z<.53
        if inside:selected.append(face.index)
    return separate_faces(mesh,selected,{'Aurora':'Aurora_Shield','Lulu':'Lulu_Bow','Teo':'Teo_Gun'}[hero])

def planar_selection(points, seeds, margin, thickness):
    """Select a rigid prop inside its planar convex hull, including its rim."""
    center=seeds.mean(axis=0)
    _,_,axes=np.linalg.svd(seeds-center,full_matrices=False)
    flat=(seeds-center) @ axes[:2].T
    ordered=sorted(set(map(tuple,flat)))
    def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
    lower=[];upper=[]
    for p in ordered:
        while len(lower)>1 and cross(lower[-2],lower[-1],p)<=0:lower.pop()
        lower.append(p)
    for p in reversed(ordered):
        while len(upper)>1 and cross(upper[-2],upper[-1],p)<=0:upper.pop()
        upper.append(p)
    hull=np.array(lower[:-1]+upper[:-1])
    projected=(points-center) @ axes[:2].T
    inside=np.abs((points-center) @ axes[2])<thickness
    for a,b in zip(hull,np.roll(hull,-1,axis=0)):
        edge=b-a
        signed=(edge[0]*(projected[:,1]-a[1])-edge[1]*(projected[:,0]-a[0]))/np.linalg.norm(edge)
        inside &= signed>=-margin
    return np.flatnonzero(inside)

def prop_bindings(mesh,name,height):
    points=np.array([v.co[:] for v in mesh.data.vertices])/height
    if name=='Lulu':
        return {}
    if name not in ('SirGura','Charger'):return {}
    # The blue shield face provides a stable plane; the hull expansion includes
    # the gold rim and back. Color is only read to locate the prop, never edited.
    shader=next(n for n in mesh.data.materials[0].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    image=shader.inputs['Base Color'].links[0].from_node.image
    pixels=np.empty(len(image.pixels),dtype=np.float32);image.pixels.foreach_get(pixels)
    pixels=pixels.reshape(image.size[1],image.size[0],4)
    colors=np.zeros((len(points),3));uv=mesh.data.uv_layers.active.data
    for loop in mesh.data.loops:
        u,v=uv[loop.index].uv
        colors[loop.vertex_index]=pixels[int(v*image.size[1])%image.size[1],int(u*image.size[0])%image.size[0],:3]
    x,y,z=points.T;r,g,b=colors.T
    blue=points[(b>r*1.15)&(b>g*1.03)&(x>.07)&(y<.04)&(z>.28)&(z<.76)]
    if len(blue)<30:raise RuntimeError(name+': shield plane not found')
    rng=np.random.default_rng(42);best=np.zeros(len(blue),dtype=bool)
    for _ in range(120):
        a,b,c=blue[rng.choice(len(blue),3,replace=False)]
        normal=np.cross(b-a,c-a);length=np.linalg.norm(normal)
        if length<1e-8:continue
        inliers=np.abs((blue-a) @ (normal/length))<.008
        if inliers.sum()>best.sum():best=inliers
    indices=planar_selection(points,blue[best],.040,.045)
    print('RIGID_SHIELD',name,'seeds',int(best.sum()),'vertices',len(indices))
    return {int(i):'LeftHand' for i in indices}

def rigid_gear(name, p):
    x,y,z=p
    # Compact geometric masks in authoring space. Hand, weapon, shield and tank
    # vertices use a rigid transform; skin between joints uses smooth weights.
    if name=='SirGura':
        if x<-.16 and y<-.10 and z>.47:return 'RightHand'
        if y>.09 and .16<z<.80:return 'Spine2'
    if name=='Charger':
        if x<-.13 and y<-.10 and z>.43:return 'RightHand'
        if y>.09 and .16<z<.80:return 'Spine2'
    if name=='Tiagolas' and abs(x)>.145 and y<-.11 and z>.47:
        return 'LeftHand' if x>0 else 'RightHand'
    if name=='Lulu':
        if y>.095 and z>.45:return 'Spine2' # quiver
        if z>.79 and abs(x)<.095:return 'Head'
    if name=='Teo':
        if y>.07 and z>.40:return 'Spine2' # rigid backpack
        if x>.145 and y<.01 and .58<z<.85:return 'LeftHand'
    return None

def skin(mesh, rig, name, profile):
    height=profile['height']; neck=profile['neck']; hip=profile['hip']; shoulder=profile['shoulder']
    bindings=prop_bindings(mesh,name,height)
    for bone in rig.data.bones:mesh.vertex_groups.new(name=bone.name)
    for v in mesh.data.vertices:
        p=v.co/height; x,y,z=p; side='Left' if x>0 else 'Right'
        prop_bones={'Aurora_Staff':'RightHand','Aurora_Shield':'LeftHand','Lulu_Bow':'LeftHand','Teo_Gun':'RightHand'}
        rigid=prop_bones.get(mesh.name) or bindings.get(v.index) or rigid_gear(name,p)
        if name=='Teo' and mesh.name!='Teo_Gun':choices=engineer_weights(p,rig,height)
        elif rigid: choices=[(rigid,1)]
        elif z>neck-.012: choices=[('Head',1)]
        elif z<.115: choices=[(side+'Foot',1)]
        elif name=='Teo' and .29<z<.58 and y<.04:
            lateral=max(0,min(1,(-x-.145)/.055))
            front=max(0,min(1,(-y-.055)/.06))
            blend=lateral*lateral*(3-2*lateral)*front*front*(3-2*front)
            keys=['RightForeArm','RightHand']
            weights=[1/(distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*.025)**4 for key in keys]
            choices=[('Spine',1-blend)]+[(key,blend*w/sum(weights)) for key,w in zip(keys,weights)]
        elif name=='Lulu' and y<-.085 and .53<z<.66 and x<.12:
            keys=['RightForeArm','RightHand']
            choices=[(key,1/(distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*.025)**5) for key in keys]
        elif abs(x)>.12 and z>hip-.12 and min(distance(v.co,rig.data.bones[side+key].head_local,rig.data.bones[side+key].tail_local) for key in ['ForeArm','Hand'])<height*.055:
            keys=[side+'Arm',side+'ForeArm',side+'Hand']
            choices=[(key,1/(distance(v.co,rig.data.bones[key].head_local,rig.data.bones[key].tail_local)+height*.025)**5) for key in keys]
        elif z<hip and (name!='Aurora' or z<.17):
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

def engineer_weights(point,rig,height):
    """Smooth body/arm/backpack transitions; no abrupt arm-to-apron thresholds."""
    x,y,z=point;world=point*height
    def smooth(a,b,value):
        t=max(0,min(1,(value-a)/(b-a)));return t*t*(3-2*t)
    result={}
    def chain(keys,amount):
        weights=[1/(distance(world,rig.data.bones[k].head_local,rig.data.bones[k].tail_local)+height*.055)**4 for k in keys]
        total=sum(weights)
        for key,w in zip(keys,weights):result[key]=result.get(key,0)+amount*w/total
    lateral=smooth(.11,.20,abs(x))
    arm=lateral*max(smooth(.38,.62,z),smooth(.04,.12,-y))*smooth(.26,.37,z)
    apron=smooth(.20,.16,abs(x))*smooth(.54,.49,z)
    arm*=1-apron
    side='Left' if x>0 else 'Right'
    leg=smooth(.48,.36,z)*(1-arm)
    head=smooth(.73,.80,z)
    backpack=smooth(.035,.105,y)*smooth(.34,.45,z)
    chain(['Hips','Spine','Spine2'],max(0,1-arm-leg)*(1-head)*(1-backpack))
    chain([side+'Arm',side+'ForeArm',side+'Hand'],arm*(1-head)*(1-backpack))
    chain([side+'UpLeg',side+'Leg',side+'Foot'],leg*(1-head)*(1-backpack))
    result['Head']=result.get('Head',0)+head*(1-backpack)
    result['Spine2']=result.get('Spine2',0)+backpack
    return [(key,weight) for key,weight in result.items() if weight>1e-8]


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
        if name=='Aurora':meshes.append(separate_staff(meshes[0],height))
        if name in ['Aurora','Lulu','Teo']:meshes.append(separate_equipment(meshes[0],name,height))
        harmonize_materials(meshes)
        rig=skeleton(name,profile)
        for mesh in meshes:skin(mesh,rig,name,profile)
        clips=animate(rig,name,height)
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
        item={'hero':name,'height':height,'bones':len(rig.data.bones),'clips':clips,'source':name+'-decoded.glb','rig':'Local Blender humanoid; procedural in-place clips'}
        report.append(item);print('UNIFIED_HERO_OK',json.dumps(item))
    (source/'build-report.json').write_text(json.dumps(report,indent=2),encoding='utf-8')

if __name__=='__main__':main()

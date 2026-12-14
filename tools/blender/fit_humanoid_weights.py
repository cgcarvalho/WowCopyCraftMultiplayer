"""Compute Blender bone-heat weights as an anatomical reference, never re-export art."""
import argparse,json,sys
from pathlib import Path
import bpy
import numpy as np
from mathutils.kdtree import KDTree

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',required=True);p.add_argument('--output',required=True)
    p.add_argument('--rigid-bone',action='append',default=[])
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path(a.source).resolve()))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and any(m.type=='ARMATURE' and m.object==rig for m in o.modifiers)]
    for bone in rig.data.bones:
        bone.use_deform=not (bone.name.startswith('Weapon') or 'Twist' in bone.name or bone.name.endswith('Palm') or bone.name.startswith('Hair'))
        if bone.name in a.rigid_bone:bone.use_deform=True
    names=[b.name for b in rig.data.bones if b.use_deform]
    source_points=[];source_weights=[]
    for mesh in meshes:
        mapping={}
        for group in mesh.vertex_groups:
            bone=rig.data.bones.get(group.name)
            while bone is not None and not bone.use_deform:bone=bone.parent
            if bone is not None:mapping[group.index]=names.index(bone.name)
        for vertex in mesh.data.vertices:
            point=mesh.matrix_world @ vertex.co
            source_points.append([point.x,point.z,-point.y]);value=np.zeros(len(names))
            for g in vertex.groups:
                if g.group in mapping:value[mapping[g.group]]+=g.weight
            if value.sum()<=0:raise RuntimeError('Source skin has an unbound vertex')
            source_weights.append(value/value.sum())
    for mesh in meshes:
        mesh.vertex_groups.clear()
        bpy.ops.object.select_all(action='DESELECT');mesh.select_set(True);bpy.context.view_layer.objects.active=mesh
        bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.remove_doubles(threshold=0.000001)
        bpy.ops.object.mode_set(mode='OBJECT')
        bpy.ops.object.select_all(action='DESELECT')
        mesh.select_set(True);rig.select_set(True);bpy.context.view_layer.objects.active=rig
        bpy.ops.object.parent_set(type='ARMATURE_AUTO',keep_transform=True)
    points=[];weights=[]
    for mesh in meshes:
        groups={g.index:names.index(g.name) for g in mesh.vertex_groups if g.name in names}
        for vertex in mesh.data.vertices:
            point=mesh.matrix_world @ vertex.co
            points.append([point.x,point.z,-point.y])
            value=np.zeros(len(names))
            for g in vertex.groups:
                if g.group in groups:value[groups[g.group]]=g.weight
            if value.sum()>0:value/=value.sum()
            weights.append(value)
    points=np.array(points);weights=np.array(weights)
    missing=weights.sum(axis=1)<.99
    print('HEAT_UNBOUND',int(missing.sum()),'of',len(weights))
    if missing.sum()>len(weights)*.20:raise RuntimeError('Bone heat could not bind the source reliably')
    tree=KDTree(int((~missing).sum()))
    for i in np.flatnonzero(~missing):tree.insert(points[i],int(i))
    tree.balance()
    original=KDTree(len(source_points))
    for i,point in enumerate(source_points):original.insert(point,i)
    original.balance()
    for i in np.flatnonzero(missing):
        _,closest,distance=tree.find(points[i])
        if distance>.10:
            _,source,match=original.find(points[i])
            if match>.00001:raise RuntimeError('Unbound source vertex could not be matched')
            weights[i]=source_weights[source]
        else:weights[i]=weights[closest]
    out=Path(a.output).resolve();out.parent.mkdir(parents=True,exist_ok=True)
    np.savez_compressed(out,points=points,weights=weights,names=np.array(names))
    print('HUMANOID_HEAT_OK',len(points),'vertices',len(names),'deforming controls')


if __name__=='__main__':main()

"""Assemble approved Lulu costumes with their intact, integrated head and neck.

Segmented models identify regions only. Keep the HD masters' 4K UVs/maps,
including the face and neck, and the game's existing animation library.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from build_charger_skins import bind_body, fit_garments, fit_grips
from combat_animations import author
from remaster_aurora import (imported, classified_faces, remove_faces, reduce_mesh,
                            export, rigid, fit_arm_cloth, fit_hands)
from restore_aurora import weld_weights
from external_model_textures import externalize


def fit_integrated_neck(mesh, config, labels):
    """Keep the source anatomy connected and bend the neck above the collar."""
    names = config['head_parts']
    ids = {labels.index(name) for name in names}
    membership = mesh.data.attributes['aurora_region']
    head_vertices = {index for face in mesh.data.polygons
                     if membership.data[face.index].value in ids for index in face.vertices}
    low, high = config.get('neck_blend', [1.34, 1.47])
    for vertex in mesh.data.vertices:
        if vertex.index in head_vertices:
            t = max(0., min(1., (vertex.co.z - low) / (high - low)))
            weight = t * t * (3 - 2 * t)
            for group in mesh.vertex_groups:
                group.remove([vertex.index])
            mesh.vertex_groups['Head'].add([vertex.index], weight, 'REPLACE')
            mesh.vertex_groups['Spine2'].add([vertex.index], 1 - weight, 'REPLACE')
        else:
            # Collars and capes belong to the torso, even when their tips extend
            # above the neck pivot. Sleeves/hands receive their fitted weights below.
            group = next((g for g in vertex.groups if mesh.vertex_groups[g.group].name == 'Head'), None)
            if group and group.weight > .99:
                mesh.vertex_groups['Head'].remove([vertex.index])
                mesh.vertex_groups['Spine2'].add([vertex.index], 1., 'REPLACE')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ['source','parts','config','output','archive','skin']:
        parser.add_argument('--'+name,required=True)
    parser.add_argument('--reuse-textures', action='store_true')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    config=json.loads(Path(args.config).read_text(encoding='utf-8-sig'))
    source=Path(args.source).resolve()
    source_hash=hashlib.sha256(source.read_bytes()).hexdigest()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.scene.render.fps=30
    normal_height=config.get('normalize_height',1.75)
    meshes=imported(source,normal_height)
    if len(meshes)!=1:raise RuntimeError('Expected a single textured Lulu master')
    body=meshes[0]
    groups=classified_faces(body,Path(args.parts).resolve(),normal_height)
    labels=list(groups)
    regions=body.data.attributes.new('aurora_region','INT','FACE')
    values=np.zeros(len(body.data.polygons),dtype=np.int32)
    for index,label in enumerate(labels):values[groups[label]]=index
    regions.data.foreach_set('value',values)
    remove=config.get('remove_parts',[]) if args.skin=='head' else []
    if 'keep_parts' in config:remove=[name for name in labels if name not in config['keep_parts']]
    for name in remove:
        if name not in groups:raise RuntimeError('Missing local region '+name)
    remove_faces(body,[i for label in remove for i in groups[label]])
    report={'hero':'Lulu','skin':args.skin,'source_sha256':source_hash,
            'source_maps':'Original 4K PBR including face/neck; segmentation textures unused'}
    if args.skin=='head':
        body.name='Lulu_Head';body.data.name='Lulu_OriginalHeadGeometry'
        export([body],args.output)
        meshes=[body]
    else:
        body.name='Lulu_'+args.skin
        gear=[]
        for name,parts in config['equipment'].items():
            ids={labels.index(label) for label in parts}
            member=body.data.attributes['aurora_region']
            chosen=[face.index for face in body.data.polygons if member.data[face.index].value in ids]
            gear.append(roster.separate_faces(body,chosen,name))
        reduce_mesh(body,config.get('body_budget',85000))
        for mesh in gear:reduce_mesh(mesh,config.get('prop_budget',12000))
        profile=config['profile']
        roster.SOCKETS['Lulu']=config['sockets']
        rig=roster.skeleton('Lulu',profile)
        roster.harmonize_materials([body,*gear])
        bind_body(body,rig,profile,config)
        fit_integrated_neck(body, config, labels)
        fit_arm_cloth(body,rig,config,labels)
        fit_garments(body,config,labels)
        fit_hands(body,config,labels)
        fit_grips(body,config)
        for mesh in gear:rigid(mesh,rig,config['equipment_bones'][mesh.name])
        meshes=[body,*gear]
        # Weld only clothing UV seams. A nocked arrow touches both hands but
        # remains a rigid RightHand prop; averaging across props blends in the
        # bow hand and bends its shaft when the archer releases the shot.
        seams=weld_weights([body])
        clips=author(rig,'Lulu',1.75)
        root=bpy.data.objects.new('Lulu_'+args.skin,None);bpy.context.collection.objects.link(root)
        rig.parent=root;root.rotation_euler.z=math.pi
        bpy.context.scene.frame_set(0)
        export([root,rig,*meshes],args.output,True)
        if args.reuse_textures:
            externalize(args.output)
        report.update({'head_source':'Intact approved costume master; no transplanted geometry',
                       'bones':len(rig.data.bones),
                       'clips':clips,'continuous_seams':seams,'equipment_bones':config['equipment_bones']})
        report['neck'] = 'Connected original topology; smooth Spine2/Head transition'
    report['triangles']=sum(len(face.vertices)-2 for mesh in meshes for face in mesh.data.polygons)
    report['output_sha256']=hashlib.sha256(Path(args.output).read_bytes()).hexdigest()
    if hashlib.sha256(source.read_bytes()).hexdigest()!=source_hash:raise RuntimeError('Read-only master changed')
    archive=Path(args.archive).resolve();archive.mkdir(parents=True,exist_ok=True)
    (archive/(args.skin+'-rig.json')).write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('LULU_SKIN_OK',json.dumps(report))


if __name__=='__main__':main()

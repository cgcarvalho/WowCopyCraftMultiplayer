"""Assemble approved Lulu costumes with the unchanged original head and hair.

Segmented models identify regions only. Keep the HD masters' 4K UVs/maps,
the original Lulu head's 2K maps, and the game's existing animation library.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_unified_roster as roster
from build_charger_skins import bind_body, fit_garments, fit_grips
from combat_animations import author
from remaster_aurora import (imported, classified_faces, remove_faces, reduce_mesh,
                            export, rigid, fit_arm_cloth, fit_hands)
from restore_aurora import weld_weights


def metal_headwear(mesh, groups, config):
    """Keep the source golden diadem while removing all generated hair/face."""
    parts = config.get('headwear_metal_parts', [])
    if not parts:
        return set()
    material = mesh.data.materials[0]
    image = next(node.image for node in material.node_tree.nodes
                 if node.type == 'TEX_IMAGE' and node.image and 'metallic' in node.image.name.lower())
    pixels = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(image.size[1], image.size[0], 4)
    uv = mesh.data.uv_layers.active.data
    keep = set()
    for label in parts:
        for index in groups[label]:
            face = mesh.data.polygons[index]
            center = sum((uv[i].uv for i in face.loop_indices), Vector((0., 0.))) / len(face.vertices)
            x = min(image.size[0] - 1, int((center.x % 1) * image.size[0]))
            y = min(image.size[1] - 1, int((center.y % 1) * image.size[1]))
            if pixels[y, x, 2] >= config.get('headwear_metal_threshold', .4):
                keep.add(index)
    if len(keep) < 50:
        raise RuntimeError('Metal diadem selection is unexpectedly empty')
    print('SOURCE_DIADEM_FACES', len(keep))
    return keep


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ['source','parts','config','output','archive','skin']:
        parser.add_argument('--'+name,required=True)
    parser.add_argument('--head')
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
    remove=config.get('remove_parts',[])
    if 'keep_parts' in config:remove=[name for name in labels if name not in config['keep_parts']]
    for name in remove:
        if name not in groups:raise RuntimeError('Missing local region '+name)
    retained = metal_headwear(body, groups, config)
    remove_faces(body,[i for label in remove for i in groups[label] if i not in retained])
    report={'hero':'Lulu','skin':args.skin,'source_sha256':source_hash,
            'source_maps':'Original 4K costume PBR, original 2K head PBR; segmentation textures unused'}
    if args.skin=='head':
        body.name='Lulu_Head';body.data.name='Lulu_OriginalHeadGeometry'
        export([body],args.output)
        meshes=[body]
    else:
        body.name='Lulu_'+args.skin
        if 'headwear' in config:
            fit=config['headwear'];ids={labels.index(name) for name in fit['parts']}
            member=body.data.attributes['aurora_region']
            indices={i for face in body.data.polygons if member.data[face.index].value in ids for i in face.vertices}
            origin=Vector(fit['origin']);scale=Vector(fit.get('scale',[1,1,1]));offset=Vector(fit.get('translation',[0,0,0]))
            for index in indices:body.data.vertices[index].co=origin+(body.data.vertices[index].co-origin)*scale+offset
        gear=[]
        for name,parts in config['equipment'].items():
            ids={labels.index(label) for label in parts}
            member=body.data.attributes['aurora_region']
            chosen=[face.index for face in body.data.polygons if member.data[face.index].value in ids]
            gear.append(roster.separate_faces(body,chosen,name))
        reduce_mesh(body,config.get('body_budget',85000))
        for mesh in gear:reduce_mesh(mesh,config.get('prop_budget',12000))
        heads=imported(Path(args.head).resolve())
        if len(heads)!=1 or heads[0].name!='Lulu_Head':raise RuntimeError('Original shared Lulu head is missing')
        head=heads[0];head.location=Vector(config.get('head_translation',[0,0,0]))
        profile=config['profile']
        roster.SOCKETS['Lulu']=config['sockets']
        rig=roster.skeleton('Lulu',profile)
        roster.harmonize_materials([body,*gear])
        bind_body(body,rig,profile,config)
        fit_arm_cloth(body,rig,config,labels)
        fit_garments(body,config,labels)
        fit_hands(body,config,labels)
        fit_grips(body,config)
        for mesh in gear:rigid(mesh,rig,config['equipment_bones'][mesh.name])
        rigid(head,rig,'Head')
        meshes=[body,*gear,head]
        # Weld only clothing UV seams. A nocked arrow touches both hands but
        # remains a rigid RightHand prop; averaging across props blends in the
        # bow hand and bends its shaft when the archer releases the shot.
        seams=weld_weights([body])
        clips=author(rig,'Lulu',1.75)
        root=bpy.data.objects.new('Lulu_'+args.skin,None);bpy.context.collection.objects.link(root)
        rig.parent=root;root.rotation_euler.z=math.pi
        bpy.context.scene.frame_set(0)
        export([root,rig,*meshes],args.output,True)
        report.update({'head_sha256':hashlib.sha256(Path(args.head).read_bytes()).hexdigest(),
                       'head_translation':config.get('head_translation',[0,0,0]),'bones':len(rig.data.bones),
                       'clips':clips,'continuous_seams':seams,'equipment_bones':config['equipment_bones']})
    report['triangles']=sum(len(face.vertices)-2 for mesh in meshes for face in mesh.data.polygons)
    report['output_sha256']=hashlib.sha256(Path(args.output).read_bytes()).hexdigest()
    if hashlib.sha256(source.read_bytes()).hexdigest()!=source_hash:raise RuntimeError('Read-only master changed')
    archive=Path(args.archive).resolve();archive.mkdir(parents=True,exist_ok=True)
    (archive/(args.skin+'-rig.json')).write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('LULU_SKIN_OK',json.dumps(report))


if __name__=='__main__':main()

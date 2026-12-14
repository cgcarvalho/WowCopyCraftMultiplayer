"""Audit runtime GLBs and optionally generate validated, lossless derived copies."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import sys
import shutil

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from asset_pipeline.glb import GlbDocument
from asset_pipeline.profiles import ROOT,load_profiles

def digest(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':')).encode()).hexdigest()

def semantic_digest(document):
    data=copy.deepcopy(document.data)
    def view(index):
        value=document.data['bufferViews'][index].copy()
        value.pop('buffer',None);value.pop('byteOffset',None)
        value['bytes_sha256']=hashlib.sha256(document.view_bytes(index)).hexdigest()
        return value
    def resolve_views(value):
        if isinstance(value,dict):
            return {key:view(child) if key=='bufferView' else resolve_views(child) for key,child in value.items()}
        if isinstance(value,list):return [resolve_views(child) for child in value]
        return value
    accessors=[digest(resolve_views(item)) for item in data.get('accessors',[])]
    for mesh in data.get('meshes',[]):
        for primitive in mesh['primitives']:
            primitive['attributes']={key:accessors[index] for key,index in primitive.get('attributes',{}).items()}
            if 'indices' in primitive:primitive['indices']=accessors[primitive['indices']]
            for target in primitive.get('targets',[]):
                for key,index in target.items():target[key]=accessors[index]
    for skin in data.get('skins',[]):
        if 'inverseBindMatrices' in skin:skin['inverseBindMatrices']=accessors[skin['inverseBindMatrices']]
    for animation in data.get('animations',[]):
        samplers=animation.pop('samplers')
        for channel in animation['channels']:
            sampler=samplers[channel['sampler']].copy()
            for key in ('input','output'):sampler[key]=accessors[sampler[key]]
            channel['sampler']=sampler
    for key in ('accessors','bufferViews','buffers'):data.pop(key,None)
    return digest(resolve_views(data))

def promote(records,destination,backup,root=ROOT):
    root=Path(root).resolve();destination=Path(destination).resolve();backup=Path(backup).resolve()
    if destination==backup or destination.is_relative_to(backup) or backup.is_relative_to(destination):
        raise ValueError('Derived assets and backups must be separate directories')
    if backup==root or backup.is_relative_to(root/'Art3D'):raise ValueError('Backup cannot overwrite runtime Art3D')
    # Validate the entire batch before changing the first runtime file.
    for entry in records:
        source=(root/entry['path']).resolve();output=(destination/entry['path']).resolve();saved=(backup/entry['path']).resolve()
        if not source.is_relative_to(root/'Art3D') or not output.is_relative_to(destination) or not saved.is_relative_to(backup):raise ValueError('Asset path escapes its root')
        if hashlib.sha256(source.read_bytes()).hexdigest()!=entry['source_sha256']:raise ValueError('Runtime changed since validation: '+entry['path'])
        if semantic_digest(GlbDocument(output))!=entry['semantic_sha256']:raise ValueError('Derived content changed: '+entry['path'])
        if saved.exists() and hashlib.sha256(saved.read_bytes()).hexdigest()!=entry['source_sha256']:raise ValueError('Choose a fresh backup directory: '+str(backup))
    for entry in records:
        source=root/entry['path'];saved=backup/entry['path']
        saved.parent.mkdir(parents=True,exist_ok=True)
        if not saved.exists():shutil.copy2(source,saved)
        shutil.copy2(destination/entry['path'],source)
        entry['runtime_sha256']=hashlib.sha256(source.read_bytes()).hexdigest()

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--derive-dir',type=Path)
    parser.add_argument('--report',type=Path,required=True)
    parser.add_argument('--apply',action='store_true',help='Promote validated derived files to runtime after backing up originals')
    parser.add_argument('--backup',type=Path)
    args=parser.parse_args()
    destination=args.derive_dir.resolve() if args.derive_dir else None
    if destination and (destination==ROOT or destination.is_relative_to(ROOT/'Art3D')):
        parser.error('Derived output must be separate from runtime/source Art3D')
    if args.apply and (not destination or not args.backup):parser.error('--apply requires --derive-dir and --backup')
    records=[]
    for hero in load_profiles()['models']:
        for path in [ROOT/'Art3D'/hero/(hero+'.glb'),*sorted((ROOT/'Art3D'/hero/'Skins').glob('*.glb'))]:
            if not path.is_file():continue
            original=GlbDocument(path);before=semantic_digest(original)
            record={'path':path.relative_to(ROOT).as_posix(),'source_bytes':path.stat().st_size,
                    'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
            document=GlbDocument(path)
            record.update(document.compact_animation_buffers())
            if semantic_digest(document)!=before:raise RuntimeError('Semantic mismatch: '+str(path))
            record['semantic_sha256']=before
            if destination:
                output=destination/path.relative_to(ROOT);output.parent.mkdir(parents=True,exist_ok=True)
                document.save(output)
                if semantic_digest(GlbDocument(output))!=before:raise RuntimeError('Roundtrip mismatch: '+str(output))
                record['derived_bytes']=output.stat().st_size
            records.append(record)
    if args.apply:promote(records,destination,args.backup)
    report={'models':len(records),'binary_removed_bytes':sum(r['removed_bytes'] for r in records),'records':records}
    args.report.parent.mkdir(parents=True,exist_ok=True)
    args.report.write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(f"Assets: {len(records)} semantically identical; {report['binary_removed_bytes']:,} unreachable binary bytes")

if __name__=='__main__':main()

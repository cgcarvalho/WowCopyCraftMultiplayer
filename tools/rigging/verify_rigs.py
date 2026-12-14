#!/usr/bin/env python3
"""Compare upgraded rigs against the saved runtime originals, including poses."""
import argparse,json
from pathlib import Path
import numpy as np
from upgrade_character_rigs import Document,world_matrices,node_matrix,sample,compose

def image_records(document):
    result=[]
    for image in document.data.get('images',[]):
        row=image.copy()
        if 'bufferView' in row:row['payload']=document.view_bytes(row.pop('bufferView'))
        result.append(row)
    return result

def same_attribute_storage(old,new,old_index,new_index):
    left=old.data['accessors'][old_index].copy();right=new.data['accessors'][new_index].copy()
    old_view=left.pop('bufferView');new_view=right.pop('bufferView')
    return left==right and old.view_bytes(old_view)==new.view_bytes(new_view)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--originals',required=True);p.add_argument('--report')
    a=p.parse_args();root=Path(__file__).resolve().parents[2];records=[]
    for old_path in sorted(Path(a.originals).resolve().rglob('*.glb')):
        relative=old_path.relative_to(Path(a.originals).resolve());new_path=root/relative
        if not new_path.is_file():continue
        old=Document(old_path);new=Document(new_path)
        checks=0
        for key in ['images','materials','textures']:
            assert (image_records(old)==image_records(new) if key=='images' else old.data.get(key)==new.data.get(key)),(relative,key)
            checks+=1
        for om,nm in zip(old.data['meshes'],new.data['meshes']):
            assert len(om['primitives'])==len(nm['primitives'])
            for op,np_ in zip(om['primitives'],nm['primitives']):
                for attribute in ['POSITION','NORMAL','TEXCOORD_0']:
                    if attribute not in op['attributes']:
                        assert attribute not in np_['attributes']
                        continue
                    assert np.array_equal(old.accessor(op['attributes'][attribute]),new.accessor(np_['attributes'][attribute])),(relative,attribute)
                    assert same_attribute_storage(old,new,op['attributes'][attribute],np_['attributes'][attribute]),(relative,attribute,'storage')
                    checks+=1
                assert np.array_equal(old.accessor(op['indices']),new.accessor(np_['indices'])),relative
                checks+=1
        # Derived GLBs may relocate views after pruning unreachable data.
        # Compare referenced storage, not a binary prefix containing dead data.
        assert image_records(old)==image_records(new),relative
        checks+=1
        names={node['name']:i for i,node in enumerate(old.data['nodes']) if 'name' in node}
        core=['Hips','Spine','Spine2','Head','LeftFoot','RightFoot','RightArm','RightForeArm','RightHand','WeaponR']
        if 'Tiagolas' not in str(relative):core+=['LeftArm','LeftForeArm','LeftHand','WeaponL']
        error=0.
        assert [x['name'] for x in old.data['animations']]==[x['name'] for x in new.data['animations']]
        for oa,na in zip(old.data['animations'],new.data['animations']):
            duration=max(float(old.accessor(s['input'])[-1,0]) for s in oa['samplers'])
            new_duration=max(float(new.accessor(s['input'])[-1,0]) for s in na['samplers'])
            assert abs(new_duration-duration)<.00001
            for time in [0,min(.12,duration*.25),min(.30,duration*.5),duration*.87]:
                worlds=[]
                for doc,animation in [(old,oa),(new,na)]:
                    local=[node_matrix(node) for node in doc.data['nodes']]
                    for node in {c['target']['node'] for c in animation['channels']}:
                        values=[sample(doc,animation,node,path,np.array([time]))[0] for path in ['translation','rotation','scale']]
                        local[node]=compose(*values)
                    worlds.append(world_matrices(doc.data['nodes'],local))
                for name in core:
                    delta=float(np.abs(worlds[0][names[name]]-worlds[1][names[name]]).max())
                    assert delta<.0008,(relative,oa['name'],time,name,delta)
                    error=max(error,delta);checks+=1
        record={'path':relative.as_posix(),'checks':checks,'pose_matrix_error':error,'geometry_uv_normals_and_images':'byte identical','status':'passed'}
        records.append(record);print('SOURCE_OK',relative,checks,'max pose error',round(error,8),flush=True)
    report={'models':records,'checks':sum(r['checks'] for r in records),'failures':0}
    if a.report:Path(a.report).write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('RIG_SOURCE_VERIFICATION_OK',report['checks'])


if __name__=='__main__':main()

#!/usr/bin/env python3
"""Upgrade existing glTF skins without re-exporting geometry or re-encoding maps.

Dependencies: numpy and Pillow. Original joints retain their indices and world
animation, so sockets, footsteps and contact clocks remain compatible. New neck
and clavicle parents share the rotation; twist joints distribute axial rotation.
"""
import argparse
import hashlib
import io
import json
import math
from pathlib import Path
import shutil
import struct
import sys
from urllib.parse import unquote

import numpy as np
from PIL import Image

VERSION = 2
HEROES = ['Tiagolas', 'Aurora', 'SirGura', 'Charger', 'Lulu', 'Teo', 'Gandalfalo']
CORE = ['Neck', 'LeftClavicle', 'RightClavicle', 'LeftUpperArmTwist',
        'RightUpperArmTwist', 'LeftForeArmTwist', 'RightForeArmTwist', 'LeftPalm', 'RightPalm']
DTYPES = {5121:np.dtype('u1'), 5123:np.dtype('<u2'), 5125:np.dtype('<u4'), 5126:np.dtype('<f4')}
WIDTHS = {'SCALAR':1, 'VEC2':2, 'VEC3':3, 'VEC4':4, 'MAT4':16}


def unit(value):
    return value / np.maximum(np.linalg.norm(value, axis=-1, keepdims=True), 1e-12)


def qmul(a, b):
    a, b = np.broadcast_arrays(a, b)
    return np.concatenate((a[..., 3:4]*b[..., :3] + b[..., 3:4]*a[..., :3] +
                           np.cross(a[..., :3], b[..., :3]),
                           a[..., 3:4]*b[..., 3:4] - np.sum(a[..., :3]*b[..., :3], axis=-1, keepdims=True)), axis=-1)


def qinv(q):
    return q * np.array([-1., -1., -1., 1.])


def qpower(q, factor):
    q = unit(np.asarray(q, dtype=np.float64))
    q = np.where(q[..., 3:4] < 0, -q, q)
    size = np.linalg.norm(q[..., :3], axis=-1, keepdims=True)
    angle = np.arctan2(size, q[..., 3:4]) * np.asarray(factor)[..., None]
    return np.concatenate((q[..., :3] / np.maximum(size, 1e-12) * np.sin(angle), np.cos(angle)), axis=-1)


def compose(t, q, s):
    t, q, s = np.asarray(t), unit(np.asarray(q)), np.asarray(s)
    shape = np.broadcast_shapes(t.shape[:-1], q.shape[:-1], s.shape[:-1])
    result = np.zeros((*shape, 4, 4), dtype=np.float64)
    x, y, z, w = np.moveaxis(np.broadcast_to(q, (*shape, 4)), -1, 0)
    result[..., :3, :3] = np.moveaxis(np.array([
        [1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
        [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]
    ]), (0, 1), (-2, -1)) * np.broadcast_to(s, (*shape, 3))[..., None, :]
    result[..., :3, 3] = t
    result[..., 3, 3] = 1
    return result


def decompose(matrices):
    matrices = np.asarray(matrices, dtype=np.float64)
    t = matrices[..., :3, 3].copy()
    s = np.linalg.norm(matrices[..., :3, :3], axis=-2)
    s[..., 0] *= np.where(np.linalg.det(matrices[..., :3, :3]) < 0, -1, 1)
    rotations = matrices[..., :3, :3] / s[..., None, :]
    quaternions = []
    for m in rotations.reshape(-1, 3, 3):
        trace = np.trace(m)
        if trace > 0:
            a = math.sqrt(1+trace)*2
            q = [(m[2,1]-m[1,2])/a, (m[0,2]-m[2,0])/a, (m[1,0]-m[0,1])/a, a/4]
        else:
            i = int(np.argmax(np.diag(m))); j = (i+1)%3; k = (j+1)%3
            a = math.sqrt(max(0, 1+m[i,i]-m[j,j]-m[k,k]))*2
            q = [0., 0., 0., (m[k,j]-m[j,k])/max(a, 1e-12)]
            q[i] = a/4; q[j] = (m[j,i]+m[i,j])/max(a, 1e-12); q[k] = (m[k,i]+m[i,k])/max(a, 1e-12)
        quaternions.append(q)
    q = unit(np.asarray(quaternions).reshape(*matrices.shape[:-2], 4))
    # Adjacent samples must use the same quaternion hemisphere.
    if q.ndim == 2:
        for i in range(1, len(q)):
            if np.dot(q[i-1], q[i]) < 0:q[i] *= -1
    return t, q, s


def smooth(a, b, value):
    value = np.clip((value-a)/(b-a), 0, 1)
    return value*value*(3-2*value)


class Document:
    def __init__(self, path):
        self.path = Path(path)
        raw = self.path.read_bytes()
        if struct.unpack_from('<III', raw) != (0x46546c67, 2, len(raw)):raise ValueError('Invalid GLB')
        size, kind = struct.unpack_from('<II', raw, 12)
        if kind != 0x4e4f534a:raise ValueError('Missing GLB JSON')
        self.data = json.loads(raw[20:20+size])
        length, kind = struct.unpack_from('<II', raw, 20+size)
        if kind != 0x004e4942:raise ValueError('Missing GLB binary')
        self.binary = bytearray(raw[28+size:28+size+length])

    def accessor(self, index):
        item = self.data['accessors'][index]
        view = self.data['bufferViews'][item['bufferView']]
        dtype = DTYPES[item['componentType']]; width = WIDTHS[item['type']]
        offset = view.get('byteOffset', 0) + item.get('byteOffset', 0)
        values = np.ndarray((item['count'], width), dtype=dtype, buffer=self.binary,
                            offset=offset, strides=(view.get('byteStride', dtype.itemsize*width), dtype.itemsize)).copy()
        if item.get('normalized') and item['componentType'] != 5126:values = values/np.iinfo(dtype).max
        return values

    def add(self, values, kind, component=5126):
        values = np.asarray(values, dtype=DTYPES[component]).reshape(-1, WIDTHS[kind])
        while len(self.binary)%4:self.binary.append(0)
        offset = len(self.binary); self.binary.extend(values.tobytes())
        views = self.data['bufferViews']; accessors = self.data['accessors']
        views.append({'buffer':0, 'byteOffset':offset, 'byteLength':values.nbytes})
        record = {'bufferView':len(views)-1, 'componentType':component, 'count':len(values), 'type':kind}
        if kind == 'SCALAR':record.update(min=[float(values.min())], max=[float(values.max())])
        accessors.append(record)
        return len(accessors)-1

    def save(self, path):
        self.data['buffers'][0]['byteLength'] = len(self.binary)
        encoded = json.dumps(self.data, separators=(',', ':'), ensure_ascii=False).encode('utf-8')
        encoded += b' '*(-len(encoded)%4)
        packed = bytes(self.binary) + b'\0'*(-len(self.binary)%4)
        total = 28+len(encoded)+len(packed)
        Path(path).write_bytes(struct.pack('<III', 0x46546c67, 2, total) +
            struct.pack('<II', len(encoded), 0x4e4f534a) + encoded +
            struct.pack('<II', len(packed), 0x004e4942) + packed)

    def image(self, image, texture_root):
        if 'uri' in image:
            data = (Path(texture_root)/unquote(image['uri'])).read_bytes()
        else:
            view = self.data['bufferViews'][image['bufferView']]
            data = self.binary[view.get('byteOffset',0):view.get('byteOffset',0)+view['byteLength']]
        with Image.open(io.BytesIO(data)) as picture:
            picture = picture.convert('RGB'); picture.thumbnail((1024,1024))
            return np.array(picture)/255.


def node_matrix(node):
    if 'matrix' in node:return np.array(node['matrix']).reshape(4,4).T
    return compose(node.get('translation',[0,0,0]), node.get('rotation',[0,0,0,1]), node.get('scale',[1,1,1]))


def world_matrices(nodes, local=None):
    parents = {c:p for p,n in enumerate(nodes) for c in n.get('children',[])}
    cache = {}
    def world(index):
        if index not in cache:
            matrix = node_matrix(nodes[index]) if local is None else local[index]
            cache[index] = world(parents[index]) @ matrix if index in parents else matrix
        return cache[index]
    return [world(i) for i in range(len(nodes))]


def sample(doc, animation, node, path, times):
    default = doc.data['nodes'][node].get(path, {'translation':[0,0,0], 'rotation':[0,0,0,1], 'scale':[1,1,1]}[path])
    for channel in animation['channels']:
        if channel['target'] != {'node':node,'path':path}:continue
        sampler = animation['samplers'][channel['sampler']]
        keys = doc.accessor(sampler['input']).ravel()
        values = doc.accessor(sampler['output'])
        if len(keys) == 1:return np.broadcast_to(values[0], (len(times),len(default))).copy()
        if sampler.get('interpolation') == 'STEP':return values[np.clip(np.searchsorted(keys,times,side='right')-1,0,len(keys)-1)]
        if sampler.get('interpolation','LINEAR') != 'LINEAR':raise ValueError('Unsupported cubic source sampler')
        before = np.clip(np.searchsorted(keys, times, side='right')-1, 0, len(keys)-2)
        f = np.clip((times-keys[before])/np.maximum(keys[before+1]-keys[before],1e-12),0,1)
        if path == 'rotation':return qmul(values[before], qpower(qmul(qinv(values[before]), values[before+1]), f))
        return values[before]*(1-f[:,None])+values[before+1]*f[:,None]
    return np.broadcast_to(default, (len(times),len(default))).copy()


def fit_tiagolas_left_arm(doc):
    """Locate the left sword: legacy weights left its hand completely unbound."""
    d=doc.data;skin=d['skins'][0];nodes=d['nodes'];world=world_matrices(nodes)
    names={nodes[i]['name']:i for i in skin['joints']}
    parents={c:p for p,n in enumerate(nodes) for c in n.get('children',[])}
    ib=doc.accessor(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    frame=world[skin['joints'][0]] @ ib[0]
    points=np.concatenate([doc.accessor(p['attributes']['POSITION']) for m in d['meshes'] for p in m['primitives']])
    points=points @ frame[:3,:3].T+frame[:3,3]
    blade=points[(points[:,0]<-.36)&(points[:,1]>1.30)]
    if len(blade)<30:raise ValueError('Tiagolas left sword landmarks not found')
    center=blade.mean(axis=0);_,_,axes=np.linalg.svd(blade-center,full_matrices=False)
    axis=axes[0]
    if axis[1]<0:axis=-axis
    tip=blade[blade[:,1]>np.quantile(blade[:,1],.96)].mean(axis=0)
    targets={'LeftArm':[-.30,1.332,.10], 'LeftForeArm':[-.36,1.17,.18],
             'LeftHand':[world[names['LeftHand']][0,3],world[names['LeftHand']][1,3],.28], 'WeaponL':tip.tolist()}
    corrections={}
    for name,point in targets.items():
        index=names[name];before=np.array(nodes[index].get('translation',[0,0,0]))
        point=np.array(point);local=np.linalg.inv(world_matrices(nodes)[parents[index]]) @ np.r_[point,1]
        nodes[index]['translation']=local[:3].tolist()
        delta=local[:3]-before
        for animation in d['animations']:
            for channel in animation['channels']:
                if channel['target']=={'node':index,'path':'translation'}:
                    sampler=animation['samplers'][channel['sampler']]
                    sampler['output']=doc.add(doc.accessor(sampler['output'])+delta,'VEC3')
        corrections[name]={'before':world[index][:3,3].tolist(),'after':point.tolist()}
    new_world=world_matrices(nodes)
    ib=np.array([np.linalg.inv(new_world[i]) @ frame for i in skin['joints']])
    skin['inverseBindMatrices']=doc.add(ib.transpose(0,2,1).reshape(-1,16),'MAT4')
    return {'joints':corrections,'blade_axis':axis.tolist(),'blade_center':center.tolist()}


def reference_weights(reference, points, slots):
    records=np.load(reference,allow_pickle=False)
    refs=records['points'];weights=records['weights'];names=records['names']
    if not np.isfinite(weights).all():raise ValueError('Non-finite reference weights')
    lookup={tuple(key):i for i,key in enumerate(np.round(refs*10000).astype(int))}
    matched=[]
    for point in points:
        key=np.round(point*10000).astype(int);candidates=[]
        for x in [-1,0,1]:
            for y in [-1,0,1]:
                for z in [-1,0,1]:
                    index=lookup.get(tuple(key+[x,y,z]))
                    if index is not None:candidates.append(index)
        if not candidates:raise ValueError('Anatomical reference does not match the source mesh')
        closest=min(candidates,key=lambda i:np.linalg.norm(refs[i]-point))
        if np.linalg.norm(refs[closest]-point)>.00005:raise ValueError('Anatomical reference match exceeds 0.05 mm')
        matched.append(closest)
    dense=np.zeros((len(points),len(slots)))
    for i,name in enumerate(names):dense[:,slots[str(name)]]=weights[matched,i]
    return dense


def upgrade(source, destination, hero, weight_reference=None):
    source, destination = Path(source), Path(destination)
    if hero=='Tiagolas' and weight_reference is None:
        weight_reference=Path(__file__).resolve().parents[2]/'Art3D/Source/RigV2/Tiagolas-heat-weights.npz'
        if not weight_reference.exists():raise ValueError('Missing anatomical reference: '+str(weight_reference))
    doc = Document(source); d = doc.data
    if d.get('extras',{}).get('copycraft_rig',{}).get('version') == VERSION:
        if source != destination:shutil.copy2(source, destination)
        return dict(d['extras']['copycraft_rig'],status='already upgraded')
    calibration=fit_tiagolas_left_arm(doc) if hero=='Tiagolas' else {}
    old_nodes = json.loads(json.dumps(d['nodes']))
    old_world = world_matrices(old_nodes)
    parents = {c:p for p,n in enumerate(old_nodes) for c in n.get('children',[])}
    skin = d['skins'][0]
    if len(d['skins']) != 1:raise ValueError('Expected one humanoid skin')
    indices = {old_nodes[i]['name']:i for i in skin['joints']}
    slots = {old_nodes[i]['name']:s for s,i in enumerate(skin['joints'])}
    original_joints = list(skin['joints'])
    inverse_binds = doc.accessor(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    bind_frame = old_world[skin['joints'][0]] @ inverse_binds[0]
    bind_error = max(np.abs(old_world[n] @ b-bind_frame).max() for n,b in zip(original_joints,inverse_binds))
    if bind_error > 0.0001:raise ValueError('Inconsistent inverse bind frame')
    head = old_world[indices['Head']][:3,3]
    hips = old_world[indices['Hips']][:3,3]
    height = {'Aurora':1.18,'Lulu':1.75,'Charger':1.85,'Teo':1.78}.get(hero,1.80)
    inserted = {}
    helpers = {}

    def add_bone(name, parent, local):
        t,q,s = decompose(local)
        node = {'name':name, 'translation':t.tolist(), 'rotation':q.tolist(), 'scale':s.tolist(),
                'extras':{'copycraft_control':True}}
        index = len(d['nodes']);d['nodes'].append(node)
        d['nodes'][parent].setdefault('children',[]).append(index)
        skin['joints'].append(index); slots[name] = len(skin['joints'])-1; indices[name] = index
        return index

    # Insert pivots, but solve the original child's local animation so its world
    # transform remains unchanged. The face, hand and weapon sockets don't drift.
    for name, child, fraction in [('Neck','Head',.62), ('LeftClavicle','LeftArm',.38), ('RightClavicle','RightArm',.38)]:
        child_index = indices[child]; parent = parents[child_index]
        rest = node_matrix(old_nodes[child_index]); local = np.eye(4)
        local[:3,3] = rest[:3,3]*fraction
        new_index = add_bone(name,parent,local)
        d['nodes'][parent]['children'].remove(child_index)
        d['nodes'][new_index]['children'] = [child_index]
        corrected = np.linalg.inv(local) @ rest
        t,q,s = decompose(corrected)
        d['nodes'][child_index].pop('matrix',None)
        d['nodes'][child_index].update(translation=t.tolist(),rotation=q.tolist(),scale=s.tolist())
        inserted[name] = (new_index,child_index,local)
    for side in ['Left','Right']:
        for name, child in [('UpperArmTwist','ForeArm'), ('ForeArmTwist','Hand')]:
            parent_name = side+('Arm' if name=='UpperArmTwist' else 'ForeArm')
            parent = indices[parent_name]
            local = np.eye(4); local[:3,3] = node_matrix(old_nodes[indices[side+child]])[:3,3]*.48
            index = add_bone(side+name,parent,local)
            helpers[side+name] = (index,parent,local,unit(node_matrix(old_nodes[indices[side+child]])[:3,3]))
        local = np.eye(4);local[1,3] = .022*height
        add_bone(side+'Palm', indices[side+'Hand'], local)

    # Long brown hair gets conservative lower-strand controls. Bald heroes and
    # rigid headwear remain attached to Head; front/face vertices are excluded.
    hair = hero in ['Aurora','Lulu']
    if hair:
        root_local = np.eye(4);root_local[:3,3] = [0,.09*height,0]
        hair_root = add_bone('HairRoot', indices['Head'], root_local)
        for name, offset in [('HairBack',[0,-.07*height,.03*height]), ('HairLeft',[.06*height,-.05*height,0]), ('HairRight',[-.06*height,-.05*height,0])]:
            local = np.eye(4);local[:3,3] = offset
            add_bone(name,hair_root,local)
    new_world = world_matrices(d['nodes'])
    rest_error = max(np.abs(new_world[i]-old_world[i]).max() for i in original_joints)
    if rest_error > .00001:raise ValueError('Original rest pose moved')
    all_binds = [*inverse_binds, *(np.linalg.inv(new_world[i]) @ bind_frame for i in skin['joints'][len(original_joints):])]
    skin['inverseBindMatrices'] = doc.add(np.array(all_binds).transpose(0,2,1).reshape(-1,16), 'MAT4')
    body_size = max(sum(d['accessors'][p['attributes']['POSITION']]['count'] for p in m['primitives']) for m in d['meshes'])
    hand_mean = (old_world[indices['LeftHand']][:3,3]+old_world[indices['RightHand']][:3,3])*.5
    forward = unit(np.array([hand_mean[0]-hips[0],0,hand_mean[2]-hips[2]]))
    lateral = unit(old_world[indices['LeftArm']][:3,3]-old_world[indices['RightArm']][:3,3])
    image_cache = {}
    influenced = {name:0 for name in [*CORE, *(['HairRoot','HairBack','HairLeft','HairRight'] if hair else [])]}
    geometry_hash = hashlib.sha256()
    for mesh in d['meshes']:
        big = sum(d['accessors'][p['attributes']['POSITION']]['count'] for p in mesh['primitives']) >= body_size*.55
        head_mesh = 'HeadGeometry' in mesh.get('name','')
        if not big and not head_mesh:continue
        for primitive in mesh['primitives']:
            a = primitive['attributes']
            if 'JOINTS_0' not in a:continue
            positions = doc.accessor(a['POSITION'])
            geometry_hash.update(positions.tobytes())
            points = positions @ bind_frame[:3,:3].T + bind_frame[:3,3]
            joints = doc.accessor(a['JOINTS_0']).astype(int)
            weights = doc.accessor(a['WEIGHTS_0'])
            dense = np.zeros((len(points),len(skin['joints'])))
            np.add.at(dense,(np.arange(len(points))[:,None],joints),weights)
            if calibration and weight_reference:
                fitted=reference_weights(weight_reference,points,slots)
                blend=smooth(.14,.22,-points[:,0])*smooth(.74,.82,points[:,1])
                legacy_arm=dense[:,[slots['LeftArm'],slots['LeftForeArm'],slots['LeftHand']]].sum(axis=1)
                blend=np.maximum(blend,smooth(.01,.10,legacy_arm))
                dense=dense*(1-blend[:,None])+fitted*blend[:,None]
                seeds=points[(fitted[:,slots['WeaponL']]>.70)&(points[:,1]>1.18)&(points[:,0]<-.25)]
                if len(seeds)<30:raise ValueError('Rigid blade surface reference is incomplete')
                center=seeds.mean(axis=0);_,_,axes=np.linalg.svd(seeds-center,full_matrices=False)
                plane=np.abs((points-center) @ axes[2])
                radius=np.linalg.norm(np.cross(points-center,axes[0]),axis=1)
                blade=(plane<.025)&(radius<.080)&(points[:,1]>1.08)&(points[:,0]<-.24)
                dense[blade]=0;dense[blade,slots['WeaponL']]=1
            head_weight = dense[:,slots['Head']].copy()
            hair_mask = np.zeros(len(points))
            if hair and 'TEXCOORD_0' in a:
                material = d['materials'][primitive['material']]
                texture = material.get('pbrMetallicRoughness',{}).get('baseColorTexture')
                if texture:
                    image_id = d['textures'][texture['index']]['source']
                    if image_id not in image_cache:image_cache[image_id] = doc.image(d['images'][image_id],destination.parent)
                    image = image_cache[image_id];uv = doc.accessor(a['TEXCOORD_0'])
                    rgb = image[(uv[:,1]*image.shape[0]).astype(int)%image.shape[0], (uv[:,0]*image.shape[1]).astype(int)%image.shape[1]]
                    r,g,b = rgb.T;dark = rgb.mean(axis=1)<.36
                    brown = (r>g*1.12)&(g>b*1.12)&dark
                    behind = (points-head) @ forward < -.025*height
                    strand = 1-smooth(head[1]-.12*height,head[1]+.11*height,points[:,1])
                    hair_mask = brown*behind*strand*(head_weight>.94)*.65
            radial = np.linalg.norm((points-head)[:,[0,2]],axis=1)
            neck_y = new_world[indices['Neck']][1,3]
            band = smooth(neck_y-.035*height,neck_y+.01*height,points[:,1]) * (1-smooth(head[1]-.005*height,head[1]+.035*height,points[:,1]))
            neck = band*(1-smooth(.045*height,.085*height,radial))*(head_weight>.025)*(hair_mask<.01)
            transfer = dense[:,slots['Head']]*neck*.8
            dense[:,slots['Head']] -= transfer;dense[:,slots['Neck']] += transfer
            for side in ['Left','Right']:
                for original, child, helper in [('Arm','ForeArm','UpperArmTwist'), ('ForeArm','Hand','ForeArmTwist')]:
                    start = old_world[indices[side+original]][:3,3];end = old_world[indices[side+child]][:3,3]
                    ray=end-start;along=(points-start) @ ray / np.dot(ray,ray)
                    middle=smooth(0,.20,along)*(1-smooth(.8,1.05,along))
                    amount=dense[:,slots[side+original]]*middle*.55
                    dense[:,slots[side+original]]-=amount;dense[:,slots[side+helper]]+=amount
                    if original=='Arm':
                        collar=dense[:,slots[side+original]]*(1-smooth(.02,.40,along))*.45
                        dense[:,slots[side+original]]-=collar;dense[:,slots[side+'Clavicle']]+=collar
                if big:
                    wrist=old_world[indices[side+'Hand']][:3,3]
                    distance=np.linalg.norm(points-wrist,axis=1)
                    palm=dense[:,slots[side+'Hand']]*(1-smooth(.035*height,.065*height,distance))*.3
                    dense[:,slots[side+'Hand']]-=palm;dense[:,slots[side+'Palm']]+=palm
            if hair:
                amount=np.minimum(dense[:,slots['Head']],hair_mask)
                dense[:,slots['Head']]-=amount
                across=(points-head) @ lateral
                left=smooth(.02*height,.07*height,across)
                right=smooth(.02*height,.07*height,-across)
                for name,portion in [('HairLeft',left),('HairRight',right),('HairBack',1-left-right)]:
                    dense[:,slots[name]]+=amount*portion
            # UV splits must not open up when a smooth mask crosses a seam.
            signature=np.column_stack((np.round(positions*1e6).astype(np.int64),joints,np.round(weights*1e6).astype(np.int64)))
            _, inverse = np.unique(signature,axis=0,return_inverse=True)
            sums=np.zeros((inverse.max()+1,dense.shape[1]));np.add.at(sums,inverse,dense)
            dense=sums[inverse]/np.bincount(inverse)[inverse,None]
            top=np.argsort(dense,axis=1)[:,-4:][:,::-1]
            values=np.take_along_axis(dense,top,axis=1)
            values/=values.sum(axis=1,keepdims=True)
            primitive['attributes']['JOINTS_0']=doc.add(top,'VEC4',5123)
            primitive['attributes']['WEIGHTS_0']=doc.add(values,'VEC4')
            for name in influenced:influenced[name]+=int(((top==slots[name])&(values>.001)).any(axis=1).sum())
    # Re-sample only the reparented channels and newly introduced controls.
    animation_error = 0.
    for animation in d['animations']:
        source_animation=json.loads(json.dumps(animation))
        times=np.unique(np.concatenate([doc.accessor(s['input']).ravel() for s in source_animation['samplers']]))
        time_id=doc.add(times,'SCALAR')
        channels=[]
        for name,(new,child,rest) in inserted.items():
            rest_child=node_matrix(old_nodes[child]);_,rest_q,_=decompose(rest_child)
            t=sample(doc,source_animation,child,'translation',times)
            q=sample(doc,source_animation,child,'rotation',times)
            s=sample(doc,source_animation,child,'scale',times)
            share=.35 if name=='Neck' else .18
            delta=qmul(q,qinv(rest_q))
            parent_q=qpower(delta,share)
            parent=compose(np.broadcast_to(rest[:3,3],t.shape),parent_q,np.ones_like(t))
            child_old=compose(t,q,s)
            corrected=np.linalg.inv(parent) @ child_old
            ct,cq,cs=decompose(corrected)
            animation_error=max(animation_error,float(np.abs(parent@compose(ct,cq,cs)-child_old).max()))
            animation['channels']=[c for c in animation['channels'] if c['target']['node'] != child]
            channels.extend([(new,'rotation',parent_q),(child,'translation',ct),(child,'rotation',cq),(child,'scale',cs)])
        for name,(index,parent,rest,axis) in helpers.items():
            _,rest_q,_=decompose(node_matrix(old_nodes[parent]))
            q=sample(doc,source_animation,parent,'rotation',times)
            delta=qmul(qinv(rest_q),q)
            xyz=axis*np.sum(delta[:,:3]*axis,axis=1,keepdims=True)
            twist=unit(np.column_stack((xyz,delta[:,3])))
            channels.append((index,'rotation',qpower(twist,-.5)))
        if hair:
            duration=float(times[-1]);phase=times/max(duration,1e-6)
            moving=animation['name'] in ['run','backpedal','strafe_left','strafe_right','dash','steel_step','charge']
            for name,offset in [('HairBack',0.),('HairLeft',.6),('HairRight',-.6)]:
                amplitude=math.radians(2.0 if moving else (.55 if animation['name']=='idle' else 1.0))
                angle=np.sin(phase*math.tau*(2 if moving else 1)+offset)*np.sin(phase*math.pi)**2*amplitude
                if animation['name']=='death':angle[:]=0
                rotations=np.zeros((len(times),4));rotations[:,0]=np.sin(angle/2);rotations[:,3]=np.cos(angle/2)
                channels.append((indices[name],'rotation',rotations))
        for node,path,values in channels:
            output=doc.add(values,'VEC4' if path=='rotation' else 'VEC3')
            sampler=len(animation['samplers']);animation['samplers'].append({'input':time_id,'output':output,'interpolation':'LINEAR'})
            animation['channels'].append({'sampler':sampler,'target':{'node':node,'path':path}})
    if animation_error>.00001:raise ValueError('Animation retargeting moved the original controls')
    report={'version':VERSION,'hero':hero,'body_type':'child' if hero=='Aurora' else ('heavy' if hero in ['Charger','SirGura'] else 'adult'),
            'original_bones':len(original_joints),'bones':len(skin['joints']),'added':list(influenced),
            'influenced_vertices':influenced,'rest_matrix_error':float(rest_error),
            'animation_matrix_error':animation_error,'bind_matrix_error':float(bind_error),
            'geometry_sha256':geometry_hash.hexdigest(),'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),
            'clips':len(d['animations']),'geometry_and_textures':'Original accessors and image buffers/URIs preserved byte-for-byte'}
    if calibration:report['anatomical_calibration']=calibration
    if weight_reference:report['anatomical_weights_sha256']=hashlib.sha256(Path(weight_reference).read_bytes()).hexdigest()
    d.setdefault('extras',{})['copycraft_rig']=report
    destination.parent.mkdir(parents=True,exist_ok=True)
    doc.save(destination)
    return report


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source');p.add_argument('--output');p.add_argument('--hero',choices=HEROES)
    p.add_argument('--all',action='store_true');p.add_argument('--project',default=str(Path(__file__).resolve().parents[2]));p.add_argument('--backup')
    p.add_argument('--report')
    p.add_argument('--weights')
    a=p.parse_args()
    if a.all:
        if not a.backup:p.error('--all requires --backup to preserve the original rigs')
        root=Path(a.project).resolve();backup=Path(a.backup).resolve();models=[]
        for hero in HEROES:
            paths=[root/'Art3D'/hero/(hero+'.glb'),*sorted((root/'Art3D'/hero/'Skins').glob('*.glb'))]
            for path in paths:
                relative=path.relative_to(root)
                saved=backup/relative
                if not saved.exists():saved.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(path,saved)
                result=upgrade(path,path,hero)
                result['runtime_sha256']=hashlib.sha256(path.read_bytes()).hexdigest()
                result['path']=relative.as_posix();models.append(result)
                print('UPGRADED',relative,'bones',result['bones'],'neck vertices',result['influenced_vertices']['Neck'],flush=True)
        report={'version':VERSION,'models':models}
    else:
        if not a.source or not a.output or not a.hero:p.error('Specify --source, --output and --hero, or --all')
        report=upgrade(a.source,a.output,a.hero,a.weights)
    if a.report:Path(a.report).write_text(json.dumps(report,indent=2),encoding='utf-8')
    if not a.all:print(json.dumps(report,indent=2))


if __name__=='__main__':main()

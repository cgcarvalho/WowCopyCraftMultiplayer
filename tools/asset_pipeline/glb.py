"""Lossless GLB container I/O shared by Blender and post-processing tools."""
import json
import struct
from pathlib import Path


class GlbDocument:
    def __init__(self, path):
        self.path=Path(path)
        raw=self.path.read_bytes()
        if len(raw)<28 or struct.unpack_from('<III',raw)!=(0x46546C67,2,len(raw)):
            raise ValueError(f'Invalid GLB header: {path}')
        offset=12;chunks={}
        while offset<len(raw):
            if offset+8>len(raw):raise ValueError('Truncated chunk header')
            size,kind=struct.unpack_from('<II',raw,offset);offset+=8
            if size%4 or offset+size>len(raw) or kind in chunks:raise ValueError('Invalid GLB chunk')
            chunks[kind]=raw[offset:offset+size];offset+=size
        if set(chunks)!={0x4E4F534A,0x004E4942}:raise ValueError('Expected JSON and BIN chunks')
        self.data=json.loads(chunks[0x4E4F534A])
        self.binary=bytearray(chunks[0x004E4942])
        if len(self.data.get('buffers',[]))!=1 or self.data['buffers'][0].get('uri'):
            raise ValueError('Expected one embedded binary buffer')
        if self.data['buffers'][0]['byteLength']>len(self.binary):raise ValueError('Truncated buffer')
        for view in self.data.get('bufferViews',[]):
            if view.get('buffer',0)!=0 or view.get('byteOffset',0)<0 or view['byteLength']<0 or view.get('byteOffset',0)+view['byteLength']>len(self.binary):
                raise ValueError('Buffer view outside binary chunk')

    def save(self, path):
        self.data['buffers'][0]['byteLength']=len(self.binary)
        encoded=json.dumps(self.data,separators=(',',':'),ensure_ascii=False).encode('utf-8')
        encoded+=b' '*(-len(encoded)%4)
        packed=bytes(self.binary)+b'\0'*(-len(self.binary)%4)
        Path(path).write_bytes(struct.pack('<III',0x46546C67,2,28+len(encoded)+len(packed))+
            struct.pack('<II',len(encoded),0x4E4F534A)+encoded+
            struct.pack('<II',len(packed),0x004E4942)+packed)

    def view_bytes(self,index):
        view=self.data['bufferViews'][index]
        start=view.get('byteOffset',0)
        return bytes(self.binary[start:start+view['byteLength']])

    def compact_animation_buffers(self):
        """Prune unreachable accessors/views; do not alter any reachable byte.

        Unknown extensions are rejected rather than guessing their references.
        Intended for derived distribution copies, never archival source assets.
        """
        allowed={'KHR_materials_unlit','KHR_texture_transform','KHR_materials_pbrSpecularGlossiness',
                 'KHR_materials_emissive_strength','KHR_materials_ior','KHR_materials_specular'}
        unknown=set(self.data.get('extensionsUsed',[]))-allowed
        if unknown:raise ValueError(f'Cannot safely prune extensions: {sorted(unknown)}')
        before=len(self.binary);old_accessor_count=len(self.data.get('accessors',[]));needed=set()
        def primitive_indices(primitive):
            needed.update(primitive.get('attributes',{}).values())
            if 'indices' in primitive:needed.add(primitive['indices'])
            for target in primitive.get('targets',[]):needed.update(target.values())
        for mesh in self.data.get('meshes',[]):
            for primitive in mesh['primitives']:primitive_indices(primitive)
        for skin in self.data.get('skins',[]):
            if 'inverseBindMatrices' in skin:needed.add(skin['inverseBindMatrices'])
        for animation in self.data.get('animations',[]):
            used=sorted({channel['sampler'] for channel in animation['channels']})
            mapping={old:new for new,old in enumerate(used)}
            animation['samplers']=[animation['samplers'][old] for old in used]
            for channel in animation['channels']:channel['sampler']=mapping[channel['sampler']]
            for sampler in animation['samplers']:needed.update((sampler['input'],sampler['output']))
        accessor_map={old:new for new,old in enumerate(sorted(needed))}
        accessors=[self.data['accessors'][old] for old in sorted(needed)]
        for mesh in self.data.get('meshes',[]):
            for primitive in mesh['primitives']:
                primitive['attributes']={key:accessor_map[value] for key,value in primitive.get('attributes',{}).items()}
                if 'indices' in primitive:primitive['indices']=accessor_map[primitive['indices']]
                for target in primitive.get('targets',[]):
                    for key,value in target.items():target[key]=accessor_map[value]
        for skin in self.data.get('skins',[]):
            if 'inverseBindMatrices' in skin:skin['inverseBindMatrices']=accessor_map[skin['inverseBindMatrices']]
        for animation in self.data.get('animations',[]):
            for sampler in animation['samplers']:
                for key in ('input','output'):sampler[key]=accessor_map[sampler[key]]
        view_ids=set()
        def visit(value,fn):
            if isinstance(value,dict):
                for key,child in value.items():
                    if key=='bufferView':fn(value,key,child)
                    else:visit(child,fn)
            elif isinstance(value,list):
                for child in value:visit(child,fn)
        for value in (accessors,self.data.get('images',[])):
            visit(value,lambda parent,key,index:view_ids.add(index))
        old_views=self.data.get('bufferViews',[]);views=[];packed=bytearray();view_map={}
        for old in sorted(view_ids):
            view=old_views[old].copy()
            while len(packed)%4:packed.append(0)
            view['byteOffset']=len(packed)
            packed.extend(self.view_bytes(old));view_map[old]=len(views);views.append(view)
        for value in (accessors,self.data.get('images',[])):
            visit(value,lambda parent,key,index:parent.__setitem__(key,view_map[index]))
        self.data['accessors']=accessors;self.data['bufferViews']=views;self.binary=packed
        return {'binary_before':before,'binary_after':len(packed),'removed_bytes':before-len(packed),
                'removed_accessors':old_accessor_count-len(accessors),'kept_accessors':len(accessors),'kept_views':len(views)}

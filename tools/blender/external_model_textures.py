"""Reuse the game's existing textures when rebuilding a GLB's geometry/rig."""
import json
import struct
from pathlib import Path
from urllib.parse import quote


def externalize(path):
    path = Path(path)
    raw = path.read_bytes()
    json_length = struct.unpack_from('<I', raw, 12)[0]
    doc = json.loads(raw[20:20 + json_length])
    binary_offset = 20 + json_length
    binary_length, binary_type = struct.unpack_from('<II', raw, binary_offset)
    assert binary_type == 0x004E4942
    binary = raw[binary_offset + 8:binary_offset + 8 + binary_length]
    removed = set()
    for item in doc.get('images', []):
        suffix = '.jpg' if item['mimeType'] == 'image/jpeg' else '.png'
        filename = path.stem + '_' + item['name'] + suffix
        if '/' in filename or '\\' in filename:
            raise RuntimeError('Texture name contains a path separator')
        if not (path.parent / filename).is_file():
            raise RuntimeError('Existing runtime texture missing: ' + filename)
        removed.add(item.pop('bufferView'))
        item.pop('mimeType')
        item['uri'] = quote(filename)
    mapping, views, packed = {}, [], bytearray()
    for index, view in enumerate(doc['bufferViews']):
        if index in removed:
            continue
        assert view.get('buffer', 0) == 0 and not view.get('extensions')
        mapping[index] = len(views)
        start = view.get('byteOffset', 0)
        while len(packed) % 4:
            packed.append(0)
        view['byteOffset'] = len(packed)
        packed.extend(binary[start:start + view['byteLength']])
        views.append(view)
    def remap(value):
        if isinstance(value, dict):
            for key, item in value.items():
                if key == 'bufferView': value[key] = mapping[item]
                else: remap(item)
        elif isinstance(value, list):
            for item in value: remap(item)
    remap(doc)
    doc['bufferViews'] = views
    doc['buffers'][0]['byteLength'] = len(packed)
    encoded = json.dumps(doc, separators=(',', ':')).encode()
    encoded += b' ' * (-len(encoded) % 4)
    packed.extend(b'\0' * (-len(packed) % 4))
    total = 12 + 8 + len(encoded) + 8 + len(packed)
    path.write_bytes(struct.pack('<III', 0x46546C67, 2, total) +
        struct.pack('<II', len(encoded), 0x4E4F534A) + encoded +
        struct.pack('<II', len(packed), 0x004E4942) + packed)

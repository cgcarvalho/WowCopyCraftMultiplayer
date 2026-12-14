"""Reuse the game's existing textures when rebuilding a GLB's geometry/rig."""
from pathlib import Path
from urllib.parse import quote
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from asset_pipeline.glb import GlbDocument


def externalize(path):
    path = Path(path)
    container=GlbDocument(path)
    doc=container.data
    binary=container.binary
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
    container.binary=packed
    container.save(path)

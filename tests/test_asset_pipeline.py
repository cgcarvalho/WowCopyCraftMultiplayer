"""Lossless compaction contracts; no Blender or third-party packages needed."""
import copy
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from asset_pipeline.glb import GlbDocument
from asset_pipeline.audit_assets import semantic_digest,promote
import hashlib


class AssetPipelineTests(unittest.TestCase):
    def fixture(self,path):
        chunks=[struct.pack('<9f',0,0,0,1,0,0,0,1,0),struct.pack('<2f',0,1),b'unreachable-data',struct.pack('<8f',0,0,0,1,0,0,0,1),b'preserved image!']
        binary=b''.join(chunks);offset=0;views=[]
        for chunk in chunks:
            views.append({'buffer':0,'byteOffset':offset,'byteLength':len(chunk)});offset+=len(chunk)
        document=GlbDocument.__new__(GlbDocument)
        document.binary=bytearray(binary)
        document.data={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(binary)}],'bufferViews':views,
            'accessors':[{'bufferView':0,'componentType':5126,'count':3,'type':'VEC3'},
                {'bufferView':1,'componentType':5126,'count':2,'type':'SCALAR'},
                {'bufferView':2,'componentType':5126,'count':4,'type':'SCALAR'},
                {'bufferView':3,'componentType':5126,'count':2,'type':'VEC4'}],
            'meshes':[{'primitives':[{'attributes':{'POSITION':0}}]}],
            'images':[{'bufferView':4,'mimeType':'image/png'}],
            'animations':[{'samplers':[{'input':1,'output':3},{'input':1,'output':2}],
                           'channels':[{'sampler':0,'target':{'node':0,'path':'rotation'}}]}]}
        document.save(path)
        return GlbDocument(path)

    def test_compaction_preserves_geometry_animation_and_images(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'source.glb';original=self.fixture(path)
            signature=semantic_digest(original);source=path.read_bytes()
            document=GlbDocument(path);result=document.compact_animation_buffers()
            self.assertGreater(result['removed_bytes'],0)
            self.assertEqual(result['removed_accessors'],1)
            self.assertEqual(signature,semantic_digest(document))
            output=Path(folder)/'derived.glb';document.save(output)
            self.assertEqual(signature,semantic_digest(GlbDocument(output)))
            self.assertEqual(path.read_bytes(),source)
            second=GlbDocument(output);self.assertEqual(second.compact_animation_buffers()['removed_bytes'],0)

    def test_unknown_extension_is_rejected_before_mutation(self):
        with tempfile.TemporaryDirectory() as folder:
            document=self.fixture(Path(folder)/'source.glb')
            document.data['extensionsUsed']=['EXT_meshopt_compression']
            before=copy.deepcopy(document.data)
            with self.assertRaises(ValueError):document.compact_animation_buffers()
            self.assertEqual(document.data,before)

    def test_truncated_container_is_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'source.glb';self.fixture(path)
            path.write_bytes(path.read_bytes()[:-4])
            with self.assertRaises(ValueError):GlbDocument(path)

    def test_out_of_bounds_view_is_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'source.glb';document=self.fixture(path)
            document.data['bufferViews'][0]['byteLength']=99999;document.save(path)
            with self.assertRaises(ValueError):GlbDocument(path)

    def test_promotion_saves_original_and_rejects_changed_output(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);relative=Path('Art3D/Test/Test.glb');source=root/relative
            source.parent.mkdir(parents=True);document=self.fixture(source)
            original=source.read_bytes();signature=semantic_digest(document)
            entry={'path':relative.as_posix(),'source_sha256':hashlib.sha256(original).hexdigest(),'semantic_sha256':signature}
            derived=root/'derived';output=derived/relative;output.parent.mkdir(parents=True)
            document.compact_animation_buffers();document.save(output)
            changed=GlbDocument(output)
            changed.binary[0:4]=struct.pack('<f',99)
            changed.save(output)
            with self.assertRaises(ValueError):promote([entry],derived,root/'backups',root)
            self.assertEqual(source.read_bytes(),original)
            document.save(output)
            promote([entry],derived,root/'backups',root)
            self.assertEqual((root/'backups'/relative).read_bytes(),original)
            self.assertEqual(semantic_digest(GlbDocument(source)),signature)
            with self.assertRaises(ValueError):promote([entry],derived,root/'derived/backups',root)
            with self.assertRaises(ValueError):promote([entry],derived,root/'other-backups',root)


if __name__=='__main__':unittest.main()

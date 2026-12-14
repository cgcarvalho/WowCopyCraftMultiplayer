#!/usr/bin/env python3
"""Capture the actual Godot rigs, including every costume, at eight review poses."""
import argparse
from pathlib import Path
import subprocess
import re
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from asset_pipeline.profiles import load_profiles

HEROES=load_profiles()['players']
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot',default='godot');p.add_argument('--output',required=True);p.add_argument('--baseline')
    p.add_argument('--heroes',nargs='+',choices=HEROES)
    a=p.parse_args();root=Path(__file__).resolve().parents[2];output=Path(a.output).resolve()
    output.mkdir(parents=True,exist_ok=True)
    for hero in a.heroes or HEROES:
        for path in [root/'Art3D'/hero/(hero+'.glb'),*sorted((root/'Art3D'/hero/'Skins').glob('*.glb'))]:
            skin='original' if path.parent.name==hero else path.stem
            command=[a.godot,'--path',str(root),'--resolution','1280x900','res://tests/rig_deformation_3d_preview.tscn','--',f'--hero={hero}',f'--skin={skin}',f'--output={output}']
            if a.baseline:command.append('--baseline='+str(Path(a.baseline).resolve()/path.relative_to(root)))
            result=subprocess.run(command,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=45)
            (output/f'{hero}-{skin}.log').write_text(result.stdout,encoding='utf-8')
            if result.returncode or 'RIG_DEFORMATION_PREVIEW_OK' not in result.stdout or re.search(r'^(ERROR:|SCRIPT ERROR:)',result.stdout,re.M):
                raise RuntimeError(result.stdout)
            print('REVIEW_OK',hero,skin,flush=True)


if __name__=='__main__':main()

"""Author original game VFX and compile them with the official Effekseer 1.80.5 CLI.

No sample effects or third-party textures are used. Sources remain editable in
Effekseer; the runtime files include editor data and all paths stay relative.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import zlib
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'Art3D/Source/Effekseer'
RUNTIME = ROOT / 'Art3D/Spells/Effekseer'
TIERS = {'low': .35, 'balanced': .65, 'high': 1.0}
PALETTES = {
    'shadow': ('7531ae', 'c68ad8', '24122f'),
    'frost': ('60bedc', 'd9f8ff', '426788'),
    'storm': ('5e9df1', 'd5efff', '35447b'),
    'holy': ('d7a84e', 'fff0bb', '826846'),
    'steel': ('d1b788', 'fff1d4', '7b7775'),
    'blood': ('a92e48', 'dd6982', '431d32'),
    'nature': ('66a57b', 'ceebac', '344b48'),
    'engineer': ('e58c39', 'ffe2a1', '49434b'),
    'arcane': ('985ad0', 'dec1ff', '3a244e'),
}
# Family, composition. Shared compositions preserve visual grammar across kits.
EFFECTS = {
    'shadow_cast': ('shadow', 'cast'), 'shadow_flight': ('shadow', 'flight'),
    'shadow_hit': ('shadow', 'burst'), 'haunt': ('shadow', 'ghost'),
    'corruption': ('shadow', 'curse'), 'agony': ('blood', 'curse'),
    'epidemic': ('shadow', 'nova'), 'chaos_hit': ('shadow', 'explosion'),
    'frost_cast': ('frost', 'cast'), 'frost_flight': ('frost', 'flight'),
    'frost_hit': ('frost', 'shatter'), 'frost_critical': ('frost', 'critical'),
    'frost_armor': ('frost', 'aura'), 'frost_field': ('frost', 'snow'),
    'storm_cast': ('storm', 'cast'), 'storm_hit': ('storm', 'electric'),
    'storm_field': ('storm', 'storm'),
    'holy_cast': ('holy', 'cast'), 'holy_heal': ('holy', 'heal'),
    'holy_guard': ('holy', 'aura'), 'holy_ground': ('holy', 'ground'),
    'holy_burst': ('holy', 'nova'),
    'steel_hit': ('steel', 'slash'), 'steel_charge': ('steel', 'cast'),
    'blood_hit': ('blood', 'slash'), 'blood_dot': ('blood', 'curse'),
    'nature_cast': ('nature', 'cast'), 'nature_hit': ('nature', 'burst'),
    'prey_mark': ('nature', 'ground'), 'pack_hit': ('nature', 'claw'),
    'muzzle': ('engineer', 'muzzle'), 'rocket_flight': ('engineer', 'flight'),
    'explosion': ('engineer', 'explosion'), 'overheat': ('engineer', 'smoke'),
    'device': ('engineer', 'aura'),
    'boss_cast': ('arcane', 'cast'), 'boss_rupture': ('arcane', 'nova'),
    'boss_channel': ('arcane', 'explosion'), 'boss_lance': ('storm', 'electric'),
    'interrupt': ('arcane', 'shatter'), 'steam': ('steel', 'smoke'),
    'thorns': ('arcane', 'shatter'),
}


def png(path, kind, size=256):
    """Deterministic antialiased alpha stamps generated from analytic shapes."""
    pixels = bytearray()
    for row in range(size):
        pixels.append(0)
        for col in range(size):
            x = (col + .5) / size * 2 - 1
            y = (row + .5) / size * 2 - 1
            r = math.hypot(x, y)
            a = math.atan2(y, x)
            if kind == 'smoke':
                noise = .64 + .13 * math.sin(x*17+y*8) + .11*math.sin(y*23-x*13) + .09*math.cos(x*37+y*29)
                alpha = max(0, 1-r*r)**2 * noise
            elif kind == 'shard':
                alpha = min(1, max(0, 1-abs(x)*3.5-abs(y))*16)
            elif kind == 'spark':
                alpha = math.exp(-x*x*130-y*y*9) * max(0, 1-r)**.4
            elif kind == 'slash':
                curve = math.hypot(x, y+.45)
                alpha = math.exp(-((curve-.68)*26)**2) * max(0, 1-r)*max(0, y+.3)*3
            elif kind == 'rune':
                ring = math.exp(-((r-.75)*70)**2)
                inner = math.exp(-((r-.55)*85)**2)*.45
                marks = math.exp(-((r-.65)*24)**2) * max(0, math.cos(a*12))**20
                alpha = max(ring, inner, marks)
            elif kind == 'claw':
                alpha = max(math.exp(-((x-s*.24-y*.23)*40)**2-y*y*3) for s in [-1,0,1])
            elif kind == 'bolt':
                curve = .1*math.sin(y*18)+.08*math.sin(y*39)
                alpha = math.exp(-((x-curve)*27)**2)*max(0, 1-abs(y))**.3
            elif kind == 'flame':
                bend=.17*math.sin(y*8)+.09*math.sin(y*19)
                width=max(.06,.44*(1-(y+.9)*.44))
                alpha=math.exp(-((x-bend)/width)**2*2)*max(0,1-((y+.03)/1.02)**2)
                alpha*=.7+.3*math.sin(x*16-y*17)**2
            elif kind == 'beam':
                alpha=math.exp(-x*x*90)*max(0,1-y*y)**.65
            elif kind == 'wave':
                alpha=min(1,math.exp(-((r-.68)*20)**2)*max(0,1-r)*3)
            elif kind == 'leaf':
                shape=abs(x-y*.28)*2.5+abs(y)*.85
                alpha=min(1,max(0,1-shape)*15)
            elif kind == 'ghost':
                face = max(0,min(1,(1-(x/.52)**2-((y+.18)/.58)**2)*14))
                jaw = max(0,min(1,(1-(x/(.30+.05*math.sin(y*22)))**2-((y-.32)/.55)**2)*9))
                eyes = max(math.exp(-((x-s*.19)/.12)**4-((y+.17)/.12)**4) for s in [-1,1])
                mouth = math.exp(-(x/.13)**4-((y-.12)/.07)**4)
                alpha = max(face,jaw*.7) * (1-min(1,eyes+mouth)) * max(0,1-r*.45)
            else:
                alpha = math.exp(-r*r*9)*max(0, 1-r)**.5
            shade=1.0
            if kind=='shard':
                shade=.58 if x<0 else .94
                shade=min(1,shade+.08*max(0,-y))
                if abs(x)<.035:shade=1.0
            elif kind=='leaf':shade=.62 if x-y*.28<0 else .96
            channel=round(shade*255)
            pixels.extend((channel, channel, channel, round(max(0, min(1, alpha))*255)))
    def chunk(tag, payload):
        return struct.pack('>I', len(payload))+tag+payload+struct.pack('>I', zlib.crc32(tag+payload))
    data = b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(pixels,9))+chunk(b'IEND',b'')
    if not path.exists() or path.read_bytes()!=data:path.write_bytes(data)


def put(parent, path, value):
    for name in path.split('/'):
        child = parent.find(name)
        if child is None: child = ET.SubElement(parent, name)
        parent = child
    parent.text = str(value)


def random_value(parent, path, center, spread=0):
    for name, value in [('Center',center),('Max',center+spread),('Min',center-spread)]:
        if path=='CommonValues/Life':value=round(value)
        put(parent, path+'/'+name, f'{value:.6g}')


def vector(parent, path, values, spread=(0,0,0), random=True):
    for axis, value, variance in zip('XYZ', values, spread):
        if random: random_value(parent, path+'/'+axis, value, variance)
        else: put(parent,path+'/'+axis,f'{value:.6g}')


def layer(children, name, texture, color, count=12, life=30, interval=.25,
          size=.15, spread=.1, velocity=0, rise=0, grow=0, alpha=220,
          blend=2, delay=0, ground=False, origin_y=0, trail=False,
          emissive=1.5, rotation_spread=180):
    node = ET.SubElement(children, 'Node')
    put(node,'Name',name)
    put(node,'CommonValues/MaxGeneration/Value',count)
    random_value(node,'CommonValues/Life',life,life*.15)
    random_value(node,'CommonValues/Generation/GenerationTime',interval)
    random_value(node,'CommonValues/Generation/GenerationTimeOffset',delay)
    if trail: put(node,'CommonValues/LocationEffectType',1)
    put(node,'LocationValues/Type',1)
    vector(node,'LocationValues/PVA/Location',(0,origin_y,0),(spread,spread*.25,spread))
    vector(node,'LocationValues/PVA/Velocity',(0,rise,0),(velocity,velocity*.4,velocity))
    put(node,'RotationValues/Type',1)
    upright=ground or texture in ['ghost','beam']
    vector(node,'RotationValues/PVA/Rotation',(90 if ground else 0,0,0),(0,0,0 if upright else rotation_spread))
    vector(node,'RotationValues/PVA/Velocity',(0,0,.35 if not upright else 0))
    put(node,'ScalingValues/Type',1)
    vector(node,'ScalingValues/PVA/Scale',(size,size,size),(size*.2,)*3)
    vector(node,'ScalingValues/PVA/Velocity',(grow,)*3)
    relative = os.path.relpath(RUNTIME/'Textures'/f'{texture}.png',SOURCE).replace('\\','/')
    put(node,'RendererCommonValues/ColorTexture',relative)
    put(node,'RendererCommonValues/AlphaBlend',blend)
    put(node,'RendererCommonValues/EmissiveScaling',emissive if blend==2 else 1.0)
    put(node,'RendererCommonValues/ZTest','True')
    put(node,'RendererCommonValues/ZWrite','False')
    put(node,'RendererCommonValues/FadeInType',1)
    put(node,'RendererCommonValues/FadeIn/Frame',min(5,life*.15))
    put(node,'RendererCommonValues/FadeOutType',1)
    put(node,'RendererCommonValues/FadeOut/Frame',life*.4)
    put(node,'DrawingValues/Type',2)
    put(node,'DrawingValues/Sprite/Billboard',2 if ground else 3)
    for channel, value in zip('RGBA', [*bytes.fromhex(color),alpha]):
        put(node,'DrawingValues/ColorAll/Fixed/'+channel,value)
    ET.SubElement(node,'Children')


def author(name, family, style, tier):
    root = ET.Element('EffekseerProject')
    put(root,'Root/Name','Root')
    children = ET.SubElement(root.find('Root'),'Children')
    tint, light, dark = PALETTES[family]
    density = TIERS[tier]
    def add(label, texture, color=tint, count=12, **kw):
        # Preserve the silhouette at isometric zoom on every quality tier.
        gain=1.25 if kw.get('ground') else {'cast':1.7,'flight':1.8,'curse':1.55,'ghost':1.5,'aura':1.5,'ground':1.4,'snow':1.5,'storm':1.45,'smoke':1.4}.get(style,1.7)
        kw['size']=kw.get('size',.15)*gain
        kw['grow']=kw.get('grow',0)*gain
        kw['alpha']=min(255,round(kw.get('alpha',220)*1.3))
        layer(children,label,texture,color,count=max(1,round(count*density)),**kw)
    loop = style in ['cast','flight','curse','aura','ground','snow','storm','smoke']
    if style == 'cast':
        add('Converging motes','spark',light,count=22,life=22,interval=1.8,size=.06,spread=.18,rise=.003)
        add('Rotating sigil','rune',count=2,life=55,interval=22,size=.46,spread=0,grow=.0015,alpha=150)
        add('Soft heart','flare',count=6,life=20,interval=7,size=.24,spread=.02,alpha=120)
        add('Held power core','flare',tint,count=3,life=38,interval=15,size=.40,spread=.01,alpha=140,emissive=2.0)
        accent={'shadow':'flame','frost':'shard','storm':'bolt','holy':'beam','nature':'leaf','steel':'slash','engineer':'spark','blood':'claw','arcane':'shard'}[family]
        add('Elemental mantle',accent,count=8,life=32,interval=4,size=.36 if accent!='beam' else .8,spread=.18,rise=.005,alpha=165,blend=1 if accent in ['flame','shard','leaf','claw','slash'] else 2)
    elif style == 'flight':
        add('Rolling plume','smoke',dark,count=22,life=26,interval=1.4,size=.38,spread=.06,rise=.003,grow=.008,alpha=125,blend=1,trail=True)
        add('Embers','spark',light,count=30,life=15,interval=.9,size=.08,spread=.09,velocity=.005,alpha=200,trail=True)
        add('Flame wisps','flame' if family in ['shadow','engineer'] else 'shard',count=12,life=22,interval=2,size=.32,spread=.10,grow=.003,alpha=180,blend=1)
        add('Visible projectile core','flare',tint,count=3,life=28,interval=12,size=.42,spread=.01,alpha=165,emissive=2.1)
    elif style in ['curse','ghost']:
        add('Soul vapor','smoke',dark,count=16,life=40,interval=2.8,size=.48,spread=.3,rise=.008,grow=.005,alpha=125,blend=1)
        add('Soul fragments','spark',count=18,life=32,interval=2.2,size=.10,spread=.27,rise=.012)
        add('Spectral seal','rune',light,count=2,life=48,interval=24,size=.72,spread=0,alpha=115)
        if style=='ghost':
            add('Spectral apparition','ghost',tint,count=1,life=44,interval=.1,size=1.1,spread=0,grow=.003,alpha=245,blend=1)
            add('Apparition claws','claw',light,count=2,life=28,interval=8,size=.65,spread=.03,grow=.012)
    elif style in ['aura','ground']:
        add('Inscribed ring','rune',count=2,life=58,interval=28,size=1.3,ground=True,spread=0,alpha=135)
        add('Rising motes','spark',light,count=26,life=40,interval=1.8,size=.07,spread=.45,rise=.012,alpha=180)
        if style=='aura':add('Orbiting facets','shard',count=14,life=32,interval=3,size=.11,spread=.38,origin_y=.4,alpha=170)
        if family=='holy':add('Ascending light shafts','beam',light,count=4,life=48,interval=12,size=.95,spread=.32,origin_y=.45,alpha=95)
    elif style in ['snow','storm']:
        add('Ground filigree','rune',count=2,life=60,interval=28,size=1.9,ground=True,spread=0,alpha=140)
        add('Falling crystals' if style=='snow' else 'Electrical branches','shard' if style=='snow' else 'bolt',tint,count=36,life=34,interval=1.0,size=.23 if style=='snow' else .7,spread=.72,origin_y=1.3,rise=-.04 if style=='snow' else -.02,alpha=205,emissive=1.5,blend=1 if style=='snow' else 2)
        add('Ground mist','smoke',count=8,life=42,interval=5,size=.7,spread=.5,rise=.002,alpha=65,blend=1)
    elif style == 'smoke':
        add('Steam plumes','smoke',dark if family=='engineer' else tint,count=22,life=45,interval=2,size=.35,spread=.2,rise=.018,grow=.009,alpha=80,blend=1)
        if family=='engineer':add('Hot sparks','spark',light,count=14,life=22,interval=3,size=.055,spread=.12,rise=.02)
    else:
        radius = 1.8 if style in ['nova','explosion'] else .7
        add('Contact flash','flare',tint,count=1,life=12 if style in ['nova','explosion','critical'] else 9,interval=.1,size=radius*1.15,spread=0,alpha=220,emissive=2.0)
        texture = {'shatter':'shard','critical':'shard','slash':'slash','claw':'claw','electric':'bolt','heal':'spark','muzzle':'spark','explosion':'flame','nova':'flame'}.get(style,'flame' if family=='shadow' else 'leaf' if family=='nature' else 'spark')
        if style in ['slash','claw']:
            add('Primary gesture',texture,tint,count=2 if style=='slash' else 1,life=24,interval=3,size=.75,spread=.02,grow=.004,alpha=245,rotation_spread=35,emissive=1.8)
        else:
            add('Primary gesture',texture,tint,count=24 if style=='critical' else 15,life=32,interval=.12,size=.36 if texture in ['bolt','flame'] else .25 if texture=='shard' else .16,spread=.06,velocity=radius*.033,rise=.012,grow=.002,alpha=230,blend=1 if texture in ['flame','shard','leaf'] else 2)
        if style in ['nova','explosion','burst','critical','heal']:
            add('Expanding shockwave','wave',count=1,life=30,interval=.1,size=.24,spread=0,grow=radius*.06,ground=style in ['nova','explosion'],alpha=210,emissive=1.9)
        if style in ['explosion','burst','nova']:
            add('Dissipating vapor','smoke',dark,count=10,life=44,interval=.4,size=.48,spread=.12,velocity=.015,rise=.016,grow=.014,alpha=130,blend=1,delay=3)
        if style=='heal':add('Restoring light','spark',count=20,life=32,interval=.2,size=.08,spread=.35,rise=.022,alpha=160)
        if style in ['slash','claw']:add('Contact sparks','spark',count=9,life=18,interval=.1,size=.06,spread=.04,velocity=.018,rise=.012)
        if style=='critical':add('Delayed secondary fracture','shard',count=12,life=24,interval=.1,size=.25,spread=.07,velocity=.030,rise=.016,delay=5)
    for path, value in [('ToolVersion','1.80.5'),('Version',3),('StartFrame',0),('EndFrame',100),('IsLoop','True' if loop else 'False')]:put(root,path,value)
    ET.indent(root,space='  ')
    path = SOURCE/f'{name}_{tier}.efkproj'
    ET.ElementTree(root).write(path,encoding='utf-8',xml_declaration=True)
    return path, loop


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--tool',type=Path,help='Official Tool/bin/Effekseer.exe')
    parser.add_argument('--only',help='One effect name for authoring iteration')
    args=parser.parse_args()
    SOURCE.mkdir(parents=True,exist_ok=True)
    (RUNTIME/'Textures').mkdir(parents=True,exist_ok=True)
    for kind in ['smoke','shard','spark','slash','rune','claw','bolt','flare','ghost','flame','beam','wave','leaf']:png(RUNTIME/'Textures'/f'{kind}.png',kind)
    manifest_path=SOURCE/'manifest.json'
    manifest=json.loads(manifest_path.read_text(encoding='utf-8'))['effects'] if args.only and manifest_path.exists() else {}
    compiled=0
    for name,(family,style) in EFFECTS.items():
        if args.only and name!=args.only:continue
        for tier in TIERS:
            source,loop=author(name,family,style,tier)
            dest=RUNTIME/f'{name}_{tier}.efkefc'
            if args.tool:
                completed=subprocess.run([str(args.tool.resolve()),'-cui','-in',str(source),'-o',str(dest)],cwd=args.tool.resolve().parent,capture_output=True,text=True,timeout=40)
                if completed.returncode or not dest.exists() or dest.read_bytes()[:4]!=b'EFKE':raise RuntimeError(f'{name}/{tier}: {completed.stdout}\n{completed.stderr}')
            manifest[dest.name]={'family':family,'composition':style,'loop':loop,'source':source.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(dest.read_bytes()).hexdigest() if dest.exists() else None}
            compiled+=1
        print(name,flush=True)
    manifest_path.write_text(json.dumps({'tool':'1.80.5','origin':'Original procedural textures and authored particle compositions; no sample assets.','effects':manifest},indent=2)+'\n',encoding='utf-8')
    print(f'{compiled} effects authored'+(' and compiled' if args.tool else ' (sources only)'))


if __name__=='__main__':main()

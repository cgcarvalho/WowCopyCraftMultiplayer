"""Original editable forest camp, using the project's stylized Blender kit.

All helper coordinates use Godot Y-up. No downloaded assets or external packages.
"""
import argparse
import json
import math
import random
import sys
from pathlib import Path
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_arenas as a

R = random.Random(731)


def mesh(name, points, faces, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata([a.v(p) for p in points], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return a.finish(obj, name, material)


def setup():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    a.M.clear()
    palette = {
        'ground': '435348', 'moss': '516752', 'earth': '6f6650',
        'stone': '64716b', 'trim': '879084', 'wood': '714b36',
        'wood_light': 'a77c4d', 'bark': '39433b', 'leaf': '203f3c',
        'leaf_light': '335448', 'cloth': '284c63', 'cloth_light': '366b7c',
        'linen': 'baba91', 'parchment': 'd6bf8f', 'ink': '46675e',
        'red': 'a64f42', 'leather': '493a35', 'gold': 'bba16b',
        'metal': '697b80', 'coal': '2d3031', 'ember': 'ff9544',
    }
    for name, color in palette.items():
        a.material(name, color, .78 if name not in ['metal', 'gold'] else .4,
                   .7 if name in ['metal', 'gold'] else 0,
                   1.4 if name == 'ember' else 0)


def floor():
    a.cyl((0, -.32, 0), 13.4, .6, 'ground', 64)
    for index in range(145):
        x, z = R.uniform(-12.4, 12.4), R.uniform(-9, 9)
        if x*x/155+z*z/85 > 1: continue
        a.orb((x, -.05, z), R.uniform(.35, 1), 'moss', (1, .08, .8), 'Moss patch')
    # Worn stepping stones guide the player between all three stations.
    for destination in [(-5.5, -1.6), (0, -3.3), (5.2, -.6), (7.8, -4.4)]:
        dx, dz = destination
        count = max(4, round(math.hypot(dx, dz)*1.5))
        for i in range(count):
            t = (i+1)/(count+1)
            x = dx*t+R.uniform(-.2, .2)
            z = 1+(dz-1)*t+R.uniform(-.2, .2)
            stone = a.cyl((x, .01, z), R.uniform(.23, .4), .06, 'stone', 7, name='Path stone')
            stone.scale.y = R.uniform(.65, 1.2)
    for i in range(22):
        t = math.tau*i/22
        a.orb((math.cos(t)*13.2, -.22, math.sin(t)*10), R.uniform(.8, 1.7),
              'stone', (1, .7, 1), 'Rock shelf')


def tent(x, z, material='cloth', width=3, depth=2.8):
    h = 2.7
    for side in [-1, 1]:
        points = []
        rows, columns = 9, 12
        for row in range(rows):
            t = row/(rows-1)
            for col in range(columns):
                u = col/(columns-1)
                wave = math.sin(u*math.pi*8)*.035*math.sin(t*math.pi)
                points.append((x+side*width*.5*t, h*(1-t)+.18+wave, z+(u-.5)*depth))
        faces = []
        for row in range(rows-1):
            for col in range(columns-1):
                i = row*columns+col
                face = (i, i+1, i+columns+1, i+columns)
                faces.append(face if side == 1 else face[::-1])
        o = mesh('Stitched tent canvas', points, faces, material)
        o.modifiers.new('Canvas thickness', 'SOLIDIFY').thickness = .025
        for t in [0, 1]:
            a.pipe([(x, h+.2, z+(t-.5)*depth), (x+side*width*.5, .2, z+(t-.5)*depth)], .035, 'gold', 'Canvas seam')
        a.pipe([(x+side*width*.5, .2, z-depth*.5), (x+side*width*.5, .2, z+depth*.5)], .045, 'linen')
        for d in [-1, 1]:
            a.pipe([(x+side*width*.5, .24, z+d*depth*.4), (x+side*(width*.5+.65), .06, z+d*(depth*.5+.4))], .015, 'linen', 'Guy rope')
            a.box((x+side*(width*.5+.65), .12, z+d*(depth*.5+.4)), (.07,.28,.07),'wood')
    for d in [-1, 1]:
        a.cyl((x, h*.5, z+d*depth*.5), .065, h+.5, 'wood_light', 10)
    # Rear canvas and two drawn-back entrance flaps leave a readable doorway.
    mesh('Rear canvas', [(x-width*.5,.1,z-depth*.5),(x+width*.5,.1,z-depth*.5),(x,h+.17,z-depth*.5)], [(0,1,2)], material)
    for side in [-1, 1]:
        o = mesh('Open entrance flap', [(x,h+.12,z+depth*.5),(x+side*width*.5,.15,z+depth*.5),(x+side*.7,.18,z+depth*.57)],[(0,1,2)],'cloth_light')
        o.modifiers.new('Flap thickness','SOLIDIFY').thickness=.025
    for i in range(8):
        a.box((x+(i-3.5)*width/8,.06,z), (width/8-.025,.1,depth+.12),'wood',.02,'Tent deck')


def barrel(x, z):
    a.cyl((x,.46,z),.37,.88,'wood',12,.32,'Provision barrel')
    for y in [.15,.72]: a.ring((x,y,z),.35,'metal',.035)
    a.cyl((x,.92,z),.32,.045,'wood_light',12)


def lantern(x, z, y=2):
    a.cyl((x,y*.5,z),.055,y,'wood',10)
    a.pipe([(x,y,z),(x+.25,y+.18,z),(x+.42,y+.05,z)],.035,'metal')
    a.box((x+.4,y-.16,z),(.28,.33,.27),'metal',.025,'Lantern frame')
    a.box((x+.4,y-.14,z+.14),(.18,.22,.01),'ember',.005,'Lantern window')
    a.cyl((x+.4,y+.06,z),.21,.12,'metal',6,0)


def camp():
    floor()
    tent(-6,-2.3)
    tent(6.5,-5.2,'red',2.8,2.5)
    tent(-7,4.5,'linen',2.3,2.2)
    # Dressing area with a tall silver mirror and clothes rail.
    a.box((-4.9,.85,-1.8),(.12,1.6,.7),'metal',.04,'Standing mirror')
    a.box((-4.82,.87,-1.8),(.025,1.35,.51),'cloth_light',.015,'Mirror glass')
    a.box((-4.9,.08,-1.8),(.65,.12,.9),'wood')
    a.pipe([(-6.8,.2,-.75),(-6.8,1.8,-.75),(-5.5,1.8,-.75),(-5.5,.2,-.75)],.045,'wood_light','Clothes rail')
    for i in range(3):
        x=-6.55+i*.38
        a.pipe([(x,1.8,-.75),(x,1.65,-.75),(x-.16,1.5,-.75),(x+.16,1.5,-.75),(x,1.65,-.75)],.018,'gold')
        mesh('Travel cloak',[(x-.15,1.5,-.75),(x+.15,1.5,-.75),(x+.25,.7,-.77),(x-.25,.7,-.72)],[(0,1,2,3)],['red','linen','cloth_light'][i])
    # Expedition table with parchment, an illustrated route and tiny landmarks.
    for x in [-.9,.9]:
        for z in [-3.7,-2.9]: a.box((x,.43,z),(.15,.84,.15),'wood')
    for i in range(6): a.box(((i-2.5)*.38,.91,-3.3),(.35,.15,1.25),'wood_light',.03,'Map table plank')
    a.box((0,1.003,-3.3),(1.65,.016,.9),'parchment',.01,'Expedition map')
    for i,(x,z) in enumerate([(-.6,-3.05),(-.18,-3.45),(.22,-3.2),(.64,-3.5)]):
        a.cyl((x,1.045,z),.07,.06,'gold',8)
        if i<3:
            nx,nz=[(-.18,-3.45),(.22,-3.2),(.64,-3.5)][i]
            a.pipe([(x,1.02,z),(nx,1.02,nz)],.013,'ink','Ink itinerary')
    a.orb((.82,1.12,-3.15),.1,'ember',name='Map compass')
    for i in range(2):
        a.cyl((-.9,1.025+i*.05,-3.45),.12,.04,'leather',12)
    # Fire ring and split logs. Dynamic flames are authored in Godot.
    for i in range(12):
        t=math.tau*i/12
        a.orb((math.cos(t)*.75,.14,.5+math.sin(t)*.75),.21,'stone',(1,.65,.85),'Fire ring stone')
    a.cyl((0,.045,.5),.63,.07,'coal',24)
    for i in range(5):
        t=i*math.pi/5
        a.pipe([(math.cos(t)*.5,.13,.5+math.sin(t)*.5),(-math.cos(t)*.5,.22,.5-math.sin(t)*.5)],.095,'wood','Split firewood')
    for i in range(15):
        a.orb((R.uniform(-.35,.35),.12,.5+R.uniform(-.35,.35)),.065,'ember',(1,.4,.8),'Glowing coal')
    for x in [-2,2]:
        a.box((x,.29,.6),(.52,.45,1.6),'wood',.12,'Campfire seat')
        for z in [0,1.1]: a.box((x,.11,z),(.7,.15,.22),'bark')
    # Training mat and equipment, with a clear approach from the campfire.
    a.cyl((5.2,.018,-.6),1.6,.03,'earth',36)
    for i in range(14):
        t=math.tau*i/14
        a.pipe([(5.2+math.cos(t)*1.65,.05,-.6+math.sin(t)*1.65),(5.2+math.cos(t+.12)*1.65,.05,-.6+math.sin(t+.12)*1.65)],.025,'linen')
    a.pipe([(7,.1,-.8),(7,1.3,-.8),(7,1.3,.7),(7,.1,.7)],.06,'wood_light','Weapon rack')
    for z in [-.5,-.05,.4]:
        a.pipe([(7, .2,z),(7,1.65,z)],.032,'metal','Practice sword')
        a.pipe([(7,.95,z-.15),(7,.95,z+.15)],.045,'gold')
    # Gate, paired pennants and the trail leaving camp.
    for x in [8,10]:
        a.cyl((x,1.5,-4),.15,3,'wood',12)
        for y in [.4,2.4]: a.ring((x,y,-4),.17,'linen',.035)
    a.pipe([(8,2.8,-4),(9,3.3,-4),(10,2.8,-4)],.14,'wood_light','Wayfarer gate')
    for x in [-3,3]:
        a.cyl((x,1.6,-4.3),.05,3.2,'wood_light',10)
        points=[(x,3,-4.3),(x+.65,2.97,-4.3),(x+.63,1.85,-4.26),(x+.33,1.62,-4.3),(x,1.85,-4.3)]
        mesh('Guild pennant',points,[(0,1,2,3,4)],'cloth')
        a.pipe([(x+.08,2.8,-4.27),(x+.53,2.8,-4.27),(x+.53,1.95,-4.23),(x+.33,1.8,-4.27),(x+.08,1.95,-4.27)],.018,'gold')
    for x,z in [(-4,-.3),(2.8,-3.8),(7.6,1.7),(-5.5,3.7)]: lantern(x,z)
    for x,z in [(-7,-.9),(-7.5,-1.1),(7.6,-4.6),(8,-5.2)]: barrel(x,z)
    for i in range(8):
        x,z=R.choice([(-7,-3.3),(7,-4.5),(-6,4.2)])
        a.box((x+R.uniform(-.6,.6),.2,z+R.uniform(-.4,.4)),(.5,.38,.45),'wood',.035,'Supply chest')
    # Layers of pines, foliage and rocks frame the clearing rather than block it.
    for i in range(48):
        t=math.tau*i/48
        x,z=math.cos(t)*R.uniform(14,19),math.sin(t)*R.uniform(11,16)
        h=R.uniform(4.8,8)
        a.cyl((x,h*.4,z),.18,h*.8,'bark',8,.1,'Pine trunk')
        for level in range(3):
            a.cyl((x,h*(.38+level*.2),z),h*(.26-level*.045),h*.48,'leaf' if level%2 else 'leaf_light',9,0,'Pine canopy')
        for j in range(3):
            a.orb((x+R.uniform(-1,1),.25,z+R.uniform(-1,1)),.6,'stone',(1,.8,1),'Forest boulder')
    for i in range(150):
        x,z=R.uniform(-11,11),R.uniform(-8,8)
        if abs(x)<7.7 and -4.5<z<4: continue
        for j in range(3):
            w=R.uniform(.06,.13);h=R.uniform(.15,.4)
            mesh('Grass blades',[(x-w,0,z),(x+w,0,z),(x+R.uniform(-.2,.2),h,z)],[(0,1,2)],'moss')


def dummy():
    for z in [-.25,.25]: a.box((0,.09,z),(.9,.14,.14),'wood')
    a.cyl((0,.7,0),.09,1.3,'wood_light',12)
    a.orb((0,1.25,0),.35,'linen',(.85,1.3,.65),'Straw torso')
    a.orb((0,1.8,0),.23,'linen',(.9,1,.9),'Straw head')
    a.pipe([(-.62,1.32,0),(.62,1.32,0)],.07,'wood_light','Practice arms')
    a.cyl((0,1.28,.245),.24,.04,'red',24).rotation_euler.x=math.pi/2
    a.cyl((0,1.28,.272),.13,.042,'linen',24).rotation_euler.x=math.pi/2
    a.cyl((0,1.28,.299),.055,.045,'red',20).rotation_euler.x=math.pi/2
    for y in [1.05,1.5]: a.ring((0,y,0),.27,'leather',.025)


def save(root, source, output):
    # Batch geometry by material for a small, predictable draw-call count.
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.convert(target='MESH')
    groups={}
    for obj in list(bpy.context.scene.objects):
        if obj.type=='MESH': groups.setdefault(obj.data.materials[0].name,[]).append(obj)
    for name, objects in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for obj in objects: obj.select_set(True)
        bpy.context.view_layer.objects.active=objects[0]
        bpy.ops.object.join(); bpy.context.object.name=root+'_'+name
    bpy.ops.wm.save_as_mainfile(filepath=str(source/(root+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',export_yup=True,
                             export_animations=False,export_cameras=False,export_lights=False)
    return {'asset':root,'bytes':output.stat().st_size,'mesh_batches':len(groups),
            'vertices':sum(len(o.data.vertices) for o in bpy.context.scene.objects if o.type=='MESH')}


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--project',required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:]);root=Path(args.project).resolve()
    source=root/'Art3D/Source/Camp';source.mkdir(parents=True,exist_ok=True);(source/'.gdignore').write_text('')
    output=root/'Art3D/Camp';output.mkdir(parents=True,exist_ok=True)
    reports=[]; setup(); camp(); reports.append(save('Camp',source,output/'Camp.glb'))
    setup();dummy();target=root/'Art3D/CampDummy';target.mkdir(parents=True,exist_ok=True)
    reports.append(save('CampDummy',source,target/'CampDummy.glb'))
    (source/'build-report.json').write_text(json.dumps(reports,indent=2)+'\n',encoding='utf-8')
    print('CAMP_BUILD_OK',reports)


if __name__=='__main__': main()

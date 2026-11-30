"""Editable stylized arena kit, built in Blender without external dependencies.

Coordinates in the helpers are Godot X/Y/Z (Y up); export converts from Blender.
Floor tops are at Y=0 and all scenery stays outside the central combat lanes.
"""
import argparse
import json
import math
import random
import struct
import sys
import types
from pathlib import Path
import bpy
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))

TAU=math.tau
M={}
R=random.Random(42)
TEXTURES=None

def v(p):return Vector((p[0],-p[2],p[1]))

def linear(c):return c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4

def material(name,color,rough=.8,metal=0,glow=0):
    mat=bpy.data.materials.new(name);mat.use_nodes=True
    rgb=[linear(int(color[i:i+2],16)/255) for i in (0,2,4)]
    shader=mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*rgb,1)
    shader.inputs['Roughness'].default_value=rough;shader.inputs['Metallic'].default_value=metal
    if glow:
        shader.inputs['Emission Color'].default_value=(*rgb,1)
        shader.inputs['Emission Strength'].default_value=glow
    M[name]=mat;return mat

def finish(obj,name,mat,bevel=0):
    obj.name=name;obj.data.materials.append(M[mat] if isinstance(mat,str) else mat)
    if obj.type=='MESH':
        uv=obj.data.uv_layers.active or obj.data.uv_layers.new(name='World projection')
        rotation=obj.rotation_euler.to_matrix()
        for face in obj.data.polygons:
            normal=rotation @ face.normal;axis=max(range(3),key=lambda i:abs(normal[i]))
            for index in face.loop_indices:
                point=obj.data.vertices[obj.data.loops[index].vertex_index].co
                point=obj.location+rotation @ Vector((point.x*obj.scale.x,point.y*obj.scale.y,point.z*obj.scale.z))
                axes=(0,1) if axis==2 else ((1,2) if axis==0 else (0,2))
                uv.data[index].uv=(point[axes[0]]/2.4,point[axes[1]]/2.4)
    if bevel:
        mod=obj.modifiers.new('Soft sculpted edges','BEVEL');mod.width=bevel;mod.segments=2
        mod.harden_normals=True
    return obj

def box(p,size,mat='stone',bevel=.04,name='Masonry'):
    bpy.ops.mesh.primitive_cube_add(size=1,location=v(p));o=bpy.context.object
    o.dimensions=(size[0],size[2],size[1]);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,mat,min(bevel,min(size)*.23))

def cyl(p,r,h,mat='stone',vertices=16,r2=None,name='Turned stone'):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices,radius1=r,radius2=r if r2 is None else r2,depth=h,location=v(p))
    obj=bpy.context.object
    for face in obj.data.polygons:face.use_smooth=len(face.vertices)==4
    return finish(obj,name,mat,.018)

def orb(p,r,mat='stone',scale=(1,1,1),name='Sculpted volume'):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=r,location=v(p))
    o=bpy.context.object;o.scale=(scale[0],scale[2],scale[1])
    for face in o.data.polygons:face.use_smooth=True
    return finish(o,name,mat)

def pipe(points,r,mat='gold',name='Pipe'):
    data=bpy.data.curves.new(name,'CURVE');data.dimensions='3D';data.resolution_u=1
    data.bevel_depth=r;data.bevel_resolution=2;data.use_fill_caps=True
    spline=data.splines.new('POLY');spline.points.add(len(points)-1)
    for point,co in zip(spline.points,points):point.co=(*v(co),1)
    o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o);return finish(o,name,mat)

def ring(p,r,mat='gold',tube=.035,tilt=0):
    bpy.ops.mesh.primitive_torus_add(major_segments=48,minor_segments=6,location=v(p),major_radius=r,minor_radius=tube)
    o=bpy.context.object;o.rotation_euler.x=tilt;return finish(o,'Inlaid ring',mat)

def crystal(p,height=1.4,mat='violet',radius=.35):
    x,y,z=p
    cyl((x,y+.15,z),radius*1.7,.3,'trim',8)
    cyl((x,y+.45*height,z),radius,height*.65,mat,6,radius*.8)
    cyl((x,y+.88*height,z),radius*.8,height*.42,mat,6,0)
    for sign in [-1,1]:
        cyl((x+sign*radius*.8,y+height*.22,z+.12),radius*.35,height*.4,mat,5,0)

def column(p,h=3.6,broken=False):
    x,y,z=p
    for height,radius,thick in [(.1,.68,.2),(.30,.58,.2),(h-.26,.56,.15),(h-.08,.70,.20)]:
        cyl((x,y+height,z),radius,thick,'trim',12)
    cyl((x,y+h*.50,z),.43,h-.60,'stone',12,.38)
    for i in range(8):
        a=TAU*i/8
        pipe([(x+math.cos(a)*.44,y+.65,z+math.sin(a)*.44),(x+math.cos(a)*.40,y+h-.5,z+math.sin(a)*.40)],.025,'trim','Carved flute')
    if broken:
        for i in range(3):
            rock=box((x+R.uniform(-.8,.8),y+.18,z+R.uniform(-.65,.65)),(.45,.3,.38),'trim',.07,'Fallen stone')
            rock.rotation_euler.z=R.uniform(-1,1)

def arch(x,z,width=3.0,base=2.7,depth=.65,mat='stone'):
    radius=width*.5
    for side in [-1,1]:
        for row in range(5):box((x+side*(radius+.25),(row+.5)*base/5,z),(.55,base/5-.03,depth),mat)
    count=13
    for i in range(count):
        a=math.pi*i/count+.012;b=math.pi*(i+1)/count-.012
        vertices=[]
        for zz in [z-depth*.5,z+depth*.5]:
            for r,angle in [(radius,a),(radius,b),(radius+.5,b),(radius+.5,a)]:vertices.append(tuple(v((x+math.cos(angle)*r,base+math.sin(angle)*r,zz))))
        mesh=bpy.data.meshes.new('Arch wedge');mesh.from_pydata(vertices,[],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
        o=bpy.data.objects.new('Carved arch',mesh);bpy.context.collection.objects.link(o);finish(o,'Carved arch',mat,.025)

def banner(x,z,mat='cloth',h=2.6):
    pipe([(x-.6,h+1,z),(x+.6,h+1,z)],.045,'gold')
    vertices=[tuple(v(p)) for p in [(x-.5,h+.9,z),(x+.5,h+.9,z),(x+.5,1,z+.1),(x,1-.25,z+.14),(x-.5,1,z+.1)]]
    mesh=bpy.data.meshes.new('Banner');mesh.from_pydata(vertices,[],[(0,1,2,3,4)])
    o=bpy.data.objects.new('Heavy cloth banner',mesh);bpy.context.collection.objects.link(o);finish(o,'Banner',mat)
    mod=o.modifiers.new('Thick cloth','SOLIDIFY');mod.thickness=.035
    pipe([(x-.48,h+.88,z+.02),(x-.48,1.05,z+.12),(x, .8,z+.15),(x+.48,1.05,z+.12),(x+.48,h+.88,z+.02)],.025,'gold')

def torch(x,z):
    cyl((x,.45,z),.36,.9,'stone',8);cyl((x,.95,z),.48,.22,'gold',12,.55)
    orb((x,1.23,z),.23,'fire',(1,1.8,1),'Brazier flame')

def floor(kind):
    box((0,-.4,0),(23.4,.7,17.4),'base',.12,'Foundation')
    if 'floor_painted' in M:
        mesh=bpy.data.meshes.new('Continuous painted arena ground')
        mesh.from_pydata([tuple(v(p)) for p in [(-11.45,0,-8.45),(-11.45,0,8.45),(11.45,0,8.45),(11.45,0,-8.45)]],[],[(0,1,2,3)])
        obj=bpy.data.objects.new('Painted arena ground',mesh);bpy.context.collection.objects.link(obj)
        finish(obj,'Painted arena ground','floor_painted')
        for index,uv in enumerate([(0,0),(0,1),(1,1),(1,0)]):mesh.uv_layers.active.data[index].uv=uv
    elif kind=='dock':
        for z in range(35):
            zz=-8.25+z*.48
            for x in range(5):
                xx=-9.12+x*4.56
                box((xx,-.035,zz),(4.52,.07,.455),'floor'+str((x+z)%4),.016,'Wide oak plank')
        for x in [-10.9,10.9]:box((x,.04,0),(.18,.12,16.9),'gold',.015)
    elif kind=='coliseum':
        box((0,-.04,0),(22.9,.08,16.9),'floor0',.03,'Packed arena sand')
        for radius in [7.9,8.2]:ring((0,.007,0),radius,'trim',.028)
        for i in range(100):
            x,z=R.uniform(-10.8,10.8),R.uniform(-7.7,7.7)
            box((x,.001,z),(.08,.006,.035),'floor'+str(i%4),.001,'Sand grain')
    else:
        for x in range(16):
            for z in range(12):
                box((-10.78+x*1.4375,-.04,-7.79+z*1.4167),(1.414,.08,1.393),'floor'+str(R.randrange(4)),.018,'Floor slab')
        for radius in [3.5,3.7]:ring((0,.007,0),radius,'inlay',.016)
        for i in range(8):
            a=TAU*i/8
            pipe([(math.cos(a)*3.7,.008,math.sin(a)*3.7),(math.cos(a)*4.15,.008,math.sin(a)*4.15)],.018,'inlay')
    for x in [-11.25,11.25]:
        box((x,.09,0),(.4,.25,17.25),'trim')
    for z in [-8.25,8.25]:box((0,.09,z),(22.5,.25,.35),'trim')
    # A low near edge keeps every playable tile visible from the elevated camera.
    for x in [-11.35,11.35]:
        for z in [-6,-2,2,6]:
            box((x,.45,z),(.38,.7,.4),'trim')
    for x in [-9,-6,-3,0,3,6,9]:box((x,.25,8.38),(2.9,.28,.28),'trim')

def rubble():
    for x in [-3.8,3.8]:
        box((x,.25,-.3),(1.35,.5,1.35),'trim',.10,'Low broken pedestal')
        cyl((x,.82,-.3),.45,.75,'stone',10,.39)
        box((x,1.24,-.3),(1.08,.15,1.08),'trim')

def ruins():
    floor('ruins');rubble()
    for x in [-10,10]:
        for z in [-6.9,4.8]:column((x,0,z),1.7 if z>0 else 3.8,True)
    for x in [-7.1,7.1]:arch(x,-8.8,2.7,2.5)
    for x in range(-10,11,2):box((x,.6,-9.05),(1.9,1.2,.9),'stone')
    cyl((0,.2,-9.5),2.3,.45,'stone',16);crystal((0,.45,-9.6),2.5,'violet',.65)
    for r in [2.2,2.7]:ring((0,3.8,-10.3),r,'gold',.055,math.pi/2)
    orbit=ring((0,3.8,-10.3),2.45,'gold',.045,math.pi/3);orbit.rotation_euler.y=.65
    for i in range(8):
        a=TAU*i/8
        orb((math.cos(a)*2.5,3.8+math.sin(a)*2.5,-10.3),.09,'gold')
    for x in [-6.8,6.8]:crystal((x,0,-2),1.3,'violet',.3)
    for x in [-9.8,9.8]:
        for i in range(8):orb((x+math.sin(i)*.35,.5+i*.27,-6.8),.22,'moss',(1,.6,1),'Climbing ivy')

def valve(x,z):
    cyl((x,.5,z),.26,1,'metal',12)
    wheel=ring((x,1.15,z),.42,'copper',.065,math.pi/2)
    for a in [0,math.pi/2]:
        pipe([(x+math.cos(a)*.38,1.15+math.sin(a)*.38,z),(x-math.cos(a)*.38,1.15-math.sin(a)*.38,z)],.035,'copper')
    orb((x,1.15,z),.10,'gold')

def forge():
    floor('forge')
    for x in [-3.8,3.8]:
        box((x,.3,-.3),(1.35,.6,1.35),'metal',.10,'Anvil pedestal')
        box((x,.85,-.3),(1,.5,.65),'metal');box((x,1.12,-.3),(1.3,.13,.8),'trim')
    for x in [-9,-6,-3,3,6,9]:box((x,1.8,-9),(2.9,3.6,.9),'stone')
    box((0,4.9,-9),(5.3,.75,1.1),'metal')
    arch(0,-8.4,4.2,2.7,mat='metal')
    box((0,1.5,-8.45),(3.1,2.8,.15),'fire',.02,'Furnace light')
    for x in [-1.4,-.9,-.45,0,.45,.9,1.4]:box((x,1.4,-8.25),(.075,2.8,.14),'metal')
    for x in [-9.8,9.8]:
        pipe([(x,.6,6),(x,2,6),(x,2,-6),(x,3.8,-7),(x*.45,3.8,-7),(x*.45,2.8,-8.8)],.28,'copper','Main pressure pipe')
        for z in [-5,-1,3,5]:
            ring((x,2,z),.33,'gold',.075,math.pi/2)
    for x in [-5.5,5.5]:
        for z in [-2.8,2.8]:
            box((x,.02,z),(1.7,.10,1.7),'metal',.04,'Vent frame')
            box((x,.08,z),(1.35,.035,1.35),'ember',.01)
            for offset in [-.5,-.25,0,.25,.5]:box((x+offset,.115,z),(.08,.06,1.45),'metal',.012)
    for x in [-6.4,6.4]:valve(x,4.8)
    for x in [-8,8]:torch(x,-6)

def flower(x,z,size=1):
    pipe([(x,0,z),(x+.08,size*.5,z),(x,size*.95,z)],.045,'root')
    for i in range(7):
        a=TAU*i/7
        petal=orb((x+math.cos(a)*.32*size,size,z+math.sin(a)*.32*size),.24*size,'petal',(1.3,.42,.8),'Moon flower petal')
        petal.rotation_euler.z=a
    orb((x,size+.1,z),size*.15,'moon')

def garden():
    floor('garden')
    for x in [-3.8,3.8]:
        orb((x,.45,-.3),.68,'stone',(1,.65,1),'Mossy boulder')
        orb((x+.15,.75,-.3),.4,'moss',(1,.28,1),'Moss cap')
    for x in [-10.5,10.5]:
        for z in [-7,-3,2,6]:
            pipe([(x,0,z),(x-.4,.7,z-.4),(x+.2,1.4,z-1)],.16,'root','Twisted root')
            flower(x+R.uniform(-.4,.4),z,1.1)
    for x in [-7.2,7.2]:flower(x,3.7,1.1)
    # Sculpted tree and branches grow behind the combat field.
    pipe([(-8,0,-9),(-8.7,2,-9),(-8,4,-9),(-8.2,6,-9)],.7,'root','Ancient tree')
    for end in [(-3,7,-10),(-12,7,-9),(-6,8,-12)]:
        pipe([(-8,3.7,-9),(-8.5,5,-9),end],.32,'root','Tree branch')
        for i in range(5):orb((end[0]+R.uniform(-1.4,1.4),end[1]+R.uniform(-.3,.6),end[2]+R.uniform(-1,1)),1.5,'leaf',(1.3,.4,1),'Sculpted leaf canopy')
    for x in [3,7]:arch(x,-9.0,2.8,2.3)
    for i in range(30):
        x=R.uniform(-10.7,10.7);z=R.choice([-7.6,7.5])
        orb((x,.12,z),.30,'moss',(1.5,.3,1),'Ground cover')
        if i%3==0:flower(x,z,.4)
    for i in range(100):
        a=TAU*i/100;r=R.uniform(7.0,8.1)
        x,z=math.cos(a)*r,math.sin(a)*r
        orb((x,.015,z),.42,'moss',(1.5,.06,1),'Moss between stones')
        for blade in range(3):
            pipe([(x+blade*.05,0,z),(x+blade*.06,.17,z+.06)],.015,'leaf','Grass blade')

def glacier():
    floor('glacier')
    for x in [-9.5,9.5]:
        for z in [-6.6,6.0]:crystal((x,0,z),1.8,'iceglow',.48)
    arch(0,-9.3,4.4,3.1,mat='ice')
    box((0,2.4,-9.5),(4.0,4.8,.25),'cloth',.12,'Sanctuary portal')
    for x in [-1.8,0,1.8]:pipe([(x,.15,-9.3),(x,4.5,-9.3)],.045,'gold')
    for i in range(6):
        a=TAU*i/6
        pipe([(0,2.5,-9.25),(math.cos(a)*1.1,2.5+math.sin(a)*1.1,-9.25)],.04,'iceglow','Frost sigil')
    for x in [-7,-4,4,7]:column((x,0,-9.3),4.3)
    for x in [-8,8]:banner(x,-8.7,'cloth',3.2)
    for x in [-13,13]:
        for z in [-10,-6,0,5]:
            cyl((x+R.uniform(-1,1),.2,z),R.uniform(1,2),R.uniform(3,6),'ice',5,0)
            orb((x,1,z),1.5,'snow',(1,.35,1),'Snow cap')
    for x in range(-10,11,2):orb((x,.08,8.4),.65,'snow',(1.8,.22,1),'Snow drift')
    for x in [-3.8,3.8]:
        box((x,.20,-.3),(1.35,.4,1.35),'ice',.15,'Low ice pedestal')
        crystal((x,.4,-.3),.75,'iceglow',.22)

def coliseum():
    floor('coliseum')
    for x in [-9,-6,-3,3,6,9]:box((x,1.3,-9.3),(2.9,2.6,.9),'stone')
    box((0,1.6,-9.1),(3.9,3.2,.14),'metal')
    for row in range(3):
        for x in [-7.3,7.3]:
            box((x,3.4+row*.6,-10.4-row*.75),(6.4,.35,.8),'trim',.06,'Gallery seating')
    for x in [-9,-6,6,9]:
        arch(x,-8.8,2.1,2.2)
        box((x,4.3,-9.2),(2.9,.45,1.4),'trim')
    arch(0,-8.5,4.2,2.8)
    for x in range(-2,3):box((x*.62,1.65,-8.7),(.16,3.3,.15),'metal')
    for x in [-10.8,10.8]:
        for z in [-6,-2,2,6]:
            column((x,0,z),1.5 if z>0 else 2.6)
            box((x*1.06,.5 if z>0 else 1,z),(1.2,1 if z>0 else 2,3.7),'stone')
    for x in [-5.6,5.6]:banner(x,-8.6,'cloth',3.6)
    for x in [-3.8,3.8]:
        box((x,.25,-.3),(1.35,.5,1.35),'trim',.08,'Training plinth')
        cyl((x,.72,-.3),.37,.6,'stone',12)

def ship(x,z,scale=1):
    # Low-poly lofted hull, deck, masts, yards, sewn sails and rigging.
    width=2.4*scale;length=7*scale
    verts=[]
    for h,w in [(-1,.25),(.1,width),(.8,width*.9)]:
        for xx,zz in [(-w,-length*.4),(-w,length*.35),(0,length*.58),(w,length*.35),(w,-length*.4),(0,-length*.58)]:verts.append(tuple(v((x+xx,h,z+zz))))
    faces=[]
    for row in range(2):
        for i in range(6):faces.append((row*6+i,row*6+(i+1)%6,(row+1)*6+(i+1)%6,(row+1)*6+i))
    faces.append(tuple(range(12,18)))
    mesh=bpy.data.meshes.new('Ship hull');mesh.from_pydata(verts,[],faces)
    o=bpy.data.objects.new('Moored sailing ship',mesh);bpy.context.collection.objects.link(o);finish(o,'Ship hull','wood')
    for zz in [-2,2]:
        zz=z+zz*scale
        pipe([(x,.4,zz),(x,8*scale,zz)],.11*scale,'wood','Mast')
        for h in [3.8,6.0]:
            pipe([(x-2*scale,h*scale,zz),(x+2*scale,h*scale,zz)],.075,'wood','Yard')
            sail=box((x,(h-.75)*scale,zz+.15),(3.8*scale,1.4*scale,.05),'sail',.015,'Canvas sail')
        for side in [-1,1]:pipe([(x+side*width,.8,zz),(x,7*scale,zz)],.018,'rope','Rigging')
    for i in range(5):orb((x-width-.02,.3,z-2.4+i*1.1),.10,'moon',name='Ship lantern')

def dock():
    floor('dock')
    for x in [-11.6,11.6]:
        for z in [-7,-3,1,5]:
            cyl((x,.05,z),.22,1.7,'wood',10)
            ring((x,.45,z),.25,'rope',.055)
        pipe([(x,.6,-7),(x,.6,7)],.055,'rope','Dock rope')
    for x in [-6.8,6.8]:
        cyl((x,.2,-3.5),.5,.4,'metal',10)
        pipe([(x,.4,-3.5),(x,2,-3.5)],.09,'copper','Lightning rod')
        for h in [.7,1.0,1.3,1.6]:ring((x,h,-3.5),.23,'metal',.05)
        orb((x,2.1,-3.5),.25,'iceglow')
    for x in [-3.8,3.8]:
        box((x,.6,-.3),(1.35,1.2,1.35),'wood',.07,'Reinforced cargo crate')
        for dx in [-.55,.55]:box((x+dx,.6,-.3),(.10,1.25,1.4),'metal',.015)
    for x in [-10,10]:
        for z in [-6.5,6.5]:
            cyl((x,.55,z),.4,1.1,'wood',12,.38)
            for h in [.2,.9]:ring((x,h,z),.41,'metal',.055)
    ship(-7.7,-13,.58);ship(7.7,-13.5,.54)
    cyl((13,2.2,-16),1,5,'stone',16,.75)
    cyl((13,4.9,-16),1.1,.7,'fire',12)
    cyl((13,5.6,-16),1.3,.8,'metal',12,0)

PALETTES={
 'ruins':('526171','89929a','333745','bb77ff','725d88'),
 'forge':('4c4140','86705a','2b2529','ffac51','902e18'),
 'garden':('647371','92977c','304b48','bda1ff','516d41'),
 'glacier':('829cae','c1d2d7','3b5970','91dcff','263f6e'),
 'coliseum':('ad865b','d3b182','6d5140','ffbd66','9c3d35'),
 'dock':('765a44','b1916e','303846','a9dcff','255071'),
}

def setup(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.preferences.filepaths.save_version=0
    M.clear();R.seed(42)
    base,trim,stone,glow,cloth=PALETTES[kind]
    material('base',stone);material('trim',trim);material('stone',stone)
    for i,factor in enumerate([.96,1.0,1.04,1.07]):
        color=''.join(f'{min(255,round(int(base[j:j+2],16)*factor)):02x}' for j in (0,2,4))
        material('floor'+str(i),color,.88)
    material('inlay','a58d63',.60,.35);material('gold','b89048',.43,.65)
    material('metal','454654',.46,.72);material('copper','b6693b',.43,.72)
    material('violet','b581f4',.34,.2,.65);material('iceglow','7acde4',.3,.15,.45)
    material('fire','ffb55c',.6,0,2.5);material('ember','c65129',.7,0,.65)
    material('wood','684832');material('rope','a28c66');material('sail','a4ada3')
    material('ice','8aaebf',.35,.12);material('snow','d7e0de',.96)
    material('cloth',cloth,.93);material('root','554c3c');material('moss','4c6846',.95)
    material('leaf','3b6257',.95);material('petal','ad98cb',.7,0,.2);material('moon','f4d59b',.6,0,1.2)
    if TEXTURES:
        stone_path=TEXTURES/'v2/ArchitectureStone.png'
        if not stone_path.exists():stone_path=TEXTURES/'Stone.png'
        stone=bpy.data.images.load(str(stone_path),check_existing=True);stone.pack()
        wood=bpy.data.images.load(str(TEXTURES/'Wood.png'),check_existing=True);wood.pack()
        names=['stone','trim']+(['floor'+str(i) for i in range(4)] if kind not in ['dock','coliseum'] else [])
        for name,image in [(name,stone) for name in names]+[(name,wood) for name in (['wood']+(['floor'+str(i) for i in range(4)] if kind=='dock' else []))]:
            tree=M[name].node_tree;shader=tree.nodes.get('Principled BSDF')
            color=list(shader.inputs['Base Color'].default_value)
            texture=tree.nodes.new('ShaderNodeTexImage');texture.image=image;texture.extension='REPEAT'
            mix=tree.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1
            mix.inputs[1].default_value=tuple(min(1,c*2.2) for c in color[:3])+(1,)
            tree.links.new(texture.outputs['Color'],mix.inputs[2]);tree.links.new(mix.outputs[0],shader.inputs['Base Color'])
        floor_path=TEXTURES/'v2'/(kind+'-ground.png')
        if floor_path.exists():
            mat=material('floor_painted','ffffff',.85)
            image=bpy.data.images.load(str(floor_path),check_existing=True);image.name=kind+'_Ground_v2';image.pack()
            texture=mat.node_tree.nodes.new('ShaderNodeTexImage');texture.image=image;texture.extension='EXTEND'
            mat.node_tree.links.new(texture.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])

def save(kind,source,output):
    objects=[o for o in bpy.context.scene.objects if o.type in ['MESH','CURVE']]
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.convert(target='MESH')
    # Join into one local-origin mesh so Godot batches the material surfaces.
    root_mesh=bpy.data.meshes.new(kind);root=bpy.data.objects.new('Arena_'+kind,root_mesh);bpy.context.collection.objects.link(root)
    root.select_set(True);bpy.context.view_layer.objects.active=root;bpy.ops.object.join()
    bpy.ops.wm.save_as_mainfile(filepath=str(source/(kind+'.blend')))
    bpy.ops.export_scene.gltf(filepath=str(output/(kind+'.glb')),export_format='GLB',use_selection=True,export_animations=False,export_cameras=False,export_lights=False)
    tint_export(output/(kind+'.glb'),kind)
    root.data.calc_loop_triangles()
    report={'arena':kind,'triangles':len(root.data.loop_triangles),'materials':len(root.data.materials),'floor_meters':[23,17]}
    print('ARENA_BUILD_OK',json.dumps(report));return report

def tint_export(path,kind):
    """Keep authored color factors when glTF exports the shared neutral albedo.

    Blender's MixRGB export preserves the image but may omit its constant tint.
    Only material JSON is changed; mesh and image binary chunks are untouched.
    """
    raw=path.read_bytes();length=struct.unpack_from('<I',raw,12)[0]
    document=json.loads(raw[20:20+length]);binary=raw[20+length:]
    for mat in document.get('materials',[]):
        pbr=mat.get('pbrMetallicRoughness',{})
        name=mat.get('name','')
        if 'baseColorTexture' not in pbr or name not in M or name=='floor_painted':continue
        shader=M[name].node_tree.nodes.get('Principled BSDF')
        color=list(shader.inputs['Base Color'].default_value)
        factor=2.4 if name=='wood' or (kind=='dock' and name.startswith('floor')) else 2.0
        pbr['baseColorFactor']=[min(1,c*factor) for c in color[:3]]+[1]
    encoded=json.dumps(document,separators=(',',':')).encode('utf-8')
    encoded+=b' '*((-len(encoded))%4)
    path.write_bytes(struct.pack('<III',0x46546c67,2,20+len(encoded)+len(binary))+struct.pack('<I',len(encoded))+b'JSON'+encoded+binary)

def main():
    global TEXTURES
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--source',required=True);p.add_argument('--arenas',nargs='+');p.add_argument('--materials-only',action='store_true')
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);source=Path(a.source).resolve();out=Path(a.output).resolve()
    source.mkdir(parents=True,exist_ok=True);out.mkdir(parents=True,exist_ok=True);(source/'.gdignore').write_text('')
    TEXTURES=source/'Textures' if (source/'Textures/Stone.png').exists() else None
    report=[]
    for kind in a.arenas or PALETTES:
        setup(kind)
        if a.materials_only:
            tint_export(out/(kind+'.glb'),kind)
            print('MATERIAL_FACTORS_OK',kind)
        else:
            globals()[kind]()
            from arena_surface_detail import decorate
            decorate(types.SimpleNamespace(**globals()),kind)
            report.append(save(kind,source,out))
    if report:
        path=source/'build-report.json'
        previous={entry['arena']:entry for entry in json.loads(path.read_text())} if path.exists() else {}
        previous.update({entry['arena']:entry for entry in report})
        path.write_text(json.dumps([previous[kind] for kind in PALETTES if kind in previous],indent=2),encoding='utf-8')

if __name__=='__main__':main()

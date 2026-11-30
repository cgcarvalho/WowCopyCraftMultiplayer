"""Visual dressing only; arena colliders and combat coordinates stay in Godot."""
import math
import random
import bpy


def rock(k, point, size, material='stone', name='Weathered cliff'):
    obj=k.orb(point,1,material,size,name)
    rng=random.Random(round(sum(point)*721))
    for vertex in obj.data.vertices:
        vertex.co *= rng.uniform(.84,1.13)
    obj.rotation_euler.z=rng.uniform(-.4,.4)
    return obj


def lantern(k,x,y,z):
    k.box((x,y,z),(.38,.54,.38),'fire',.035,'Warm lantern glass')
    for dx in [-.22,.22]:
        for dz in [-.22,.22]:k.pipe([(x+dx,y-.3,z+dz),(x+dx,y+.3,z+dz)],.035,'metal')
    for yy in [y-.32,y+.32]:k.box((x,yy,z),(.56,.09,.56),'metal',.025,'Lantern frame')
    k.cyl((x,y+.49,z),.37,.27,'metal',4,0,'Lantern roof')


def masonry(k,x,z,width,height,material='stone'):
    rows=round(height/.54)
    for row in range(rows):
        for column in range(round(width/1.0)):
            xx=x-width*.5+.5+column+(.25 if row%2 else 0)
            k.box((xx,.3+row*.54,z),(.94,.50,.5),material,.05,'Individual worn masonry')


def foliage(k,x,z,rng):
    # Tapered mesh leaves with a raised central vein, rather than flat discs.
    for i in range(7):
        angle=i*math.tau/7+rng.uniform(-.3,.3)
        length=rng.uniform(.35,.8)
        dx,dz=math.cos(angle),math.sin(angle)
        px,pz=-dz,dx
        verts=[(x,0.04,z),(x+dx*length*.5+px*.16,.18,z+dz*length*.5+pz*.16),
               (x+dx*length,.34,z+dz*length),(x+dx*length*.5-px*.16,.18,z+dz*length*.5-pz*.16),
               (x+dx*length*.5,.26,z+dz*length*.5)]
        mesh=bpy.data.meshes.new('Carved leaf');mesh.from_pydata([tuple(k.v(v)) for v in verts],[],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])
        obj=bpy.data.objects.new('Ground fern',mesh);bpy.context.collection.objects.link(obj);k.finish(obj,'Ground fern','leaf')


def canopy_leaf(k,point,size,angle,material):
    x,y,z=point;dx,dz=math.cos(angle),math.sin(angle);px,pz=-dz,dx
    coords=[(x-dx*size*.45,y-.05,z-dz*size*.45),
            (x+px*size*.35,y,z+pz*size*.35),
            (x+dx*size*.65,y+.12,z+dz*size*.65),
            (x-px*size*.35,y,z-pz*size*.35),(x,y+.13,z)]
    mesh=bpy.data.meshes.new('Curved canopy leaf');mesh.from_pydata([tuple(k.v(p)) for p in coords],[],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])
    obj=bpy.data.objects.new('Sculpted canopy leaf',mesh);bpy.context.collection.objects.link(obj);k.finish(obj,'Sculpted canopy leaf',material)
    values=[(.5,1),(0,.5),(.5,0),(1,.5),(.5,.5)]
    for loop in mesh.loops:mesh.uv_layers.active.data[loop.index].uv=values[loop.vertex_index]


def common(k,kind,rng):
    # Deep irregular skirts and distant silhouettes replace the exposed flat slab.
    if kind not in ['dock','coliseum','forge']:
        for side in [-1,1]:
            for z in [-9,-5,-1,3,7]:
                rock(k,(side*11.5,-1.8,z),(1.0,2.1,2.1),'ice' if kind=='glacier' else 'stone')
        for x in range(-10,11,3):
            rock(k,(x,-2.0,8.9),(1.9,2.3,1),'ice' if kind=='glacier' else 'stone')
        for x in [-17,-14,14,17]:
            rock(k,(x,-2,-14-rng.uniform(0,4)),(rng.uniform(2,3),rng.uniform(4,7),3),'ice' if kind=='glacier' else 'stone','Distant crag')
    if kind in ['ruins','garden']:
        for side in [-1,1]:
            for z in [-7,-4,0,4,7]:
                foliage(k,side*rng.uniform(10.0,10.9),z,rng)
        for i in range(36):
            x=rng.uniform(-10.7,10.7);z=rng.choice([-7.6,7.5])+rng.uniform(-.2,.2)
            rock(k,(x,.08,z),(.12,.09,.16),'trim','Scattered broken stone')


def decorate(k,kind):
    rng=random.Random(1907)
    common(k,kind,rng)
    if kind=='ruins':
        for x in [-9.5,-6,6,9.5]:
            masonry(k,x,-9.4,2.2,2.3)
        for radius in [2.8,3.15]:
            k.ring((0,3.5,-10.2),radius,'gold',.065,math.pi/2)
        for x in [-1.2,0,1.2]:k.crystal((x,.45,-9.6),2.9 if x==0 else 1.7,'violet',.42)
        for y,width in [(.10,5.0),(.28,4.5),(.45,4.0)]:k.box((0,y,-8.8),(width,.18,1.8),'trim',.07,'Shrine stair')
        for side in [-1,1]:
            for z in [-6.7,5.4]:
                k.box((side*9.5,.25,z),(1.4,.5,1.4),'stone',.07)
                k.crystal((side*9.5,.55,z),1.1,'violet',.32)
                for i in range(5):
                    k.flower(side*9.7+rng.uniform(-.8,.8),z+rng.uniform(-.7,.7),.25)
        for x in [-12.5,12.5]:
            for z in [-12,-7]:k.column((x,-.6,z),rng.uniform(3,5),True)
    elif kind=='forge':
        for x in [-8,-5.5,5.5,8]:
            for y in [1.4,3.0]:
                k.box((x,y,-8.42),(1.45,.95,.18),'metal',.06,'Riveted furnace panel')
                for dx in [-.57,.57]:
                    for dy in [-.32,.32]:k.orb((x+dx,y+dy,-8.28),.06,'gold',name='Panel rivet')
        for x in [-7.3,-3.9,3.9,7.3]:lantern(k,x,2.7,-8.1)
        k.box((0,4.5,-8.0),(1.45,.22,.22),'gold',.025,'Forge hammer crosspiece')
        k.box((0,4.6,-7.98),(.20,1.15,.20),'gold',.025,'Forge hammer handle')
        for x in [-10.7,10.7]:
            for z in [-5,-1,3,6]:
                k.box((x,.3,z),(.65,.6,.8),'metal',.05,'Pressure machinery housing')
                k.cyl((x,.7,z),.25,.2,'copper',12)
        for side in [-1,1]:
            for i in range(18):
                x=side*rng.uniform(10.1,10.8);z=rng.uniform(-7,7)
                rock(k,(x,.07,z),(.10,.08,.14),'metal','Coal and slag')
    elif kind=='garden':
        k.material('leaf_lit','406d56',.9);k.material('leaf_dark','244c3b',.95)
        for obj in list(bpy.context.scene.objects):
            if obj.name.startswith(('Moss between stones','Grass blade','Sculpted leaf canopy','Ancient tree','Tree branch')):
                bpy.data.objects.remove(obj,do_unlink=True)
        for side in [-1,1]:
            # Root buttresses and layered canopy frame the rear corners.
            x=side*10.6
            for z in [-10.5,-5]:
                for i in range(5):
                    angle=i*math.tau/5
                    k.pipe([(x+math.cos(angle)*1.8,.05,z+math.sin(angle)*1.4),(x+math.cos(angle)*.7,1,z),(x,3.0,z)],.20,'root','Buttress root')
                k.pipe([(x,1,z),(x+side*.3,2.5,z),(x-side*.4,4,z-.4),(x+side*.3,5.6,z-.8)],.62,'root','Twisted tree trunk')
                for i in range(20):
                    angle=i*math.tau/20;radius=rng.uniform(.5,2)
                    xx=x+math.cos(angle)*radius;zz=z+math.sin(angle)*radius;yy=rng.uniform(4.4,5.7)
                    k.pipe([(x,3.6,z),(xx,yy-.25,zz)],.055,'root','Leafy bough')
                    for j in range(12):
                        canopy_leaf(k,(xx+rng.uniform(-.6,.6),yy+rng.uniform(-.3,.3),zz+rng.uniform(-.6,.6)),rng.uniform(.35,.65),rng.uniform(0,math.tau),'leaf_lit' if j%3 else 'leaf_dark')
                for i in range(6):
                    xx=x+rng.uniform(-1.7,1.7);zz=z+rng.uniform(-1,1)
                    k.pipe([(xx,5,zz),(xx+.12,4.3,zz),(xx-.05,3.4,zz)],.035,'root','Hanging flowering vine')
                    for yy in [3.5,3.9,4.3]:k.orb((xx,yy,zz),.12,'petal',(1,.8,1),'Hanging violet blossom')
        for side in [-1,1]:
            for z in [-7,-4,0,4,7]:
                for j in range(3):foliage(k,side*rng.uniform(9.7,10.9),z+rng.uniform(-.6,.6),rng)
        for x in [-8.5,8.5]:
            for z in [-6,5.5]:
                k.flower(x,z,1.05)
                k.flower(x+.55,z+.3,.45)
        k.orb((4,2,-15),.95,'moon',name='Distant full moon')
        for x in [10.8,12.4,14]:
            rock(k,(x,-1,-16),(1.1,4.8,2.6),'stone','Waterfall cliff')
            k.box((x,0,-14.4),(.55,8,.10),'iceglow',.02,'Distant falling moonlit water')
    elif kind=='glacier':
        for obj in list(bpy.context.scene.objects):
            if obj.name.startswith('Snow cap'):bpy.data.objects.remove(obj,do_unlink=True)
        for x in [-17,-14,14,17]:
            for z in [-12,-5,3]:
                height=rng.uniform(3.0,7.5)
                rock(k,(x,-1,z),(1.5,height,2.0),'ice','Jagged glacial ridge')
                rock(k,(x,height*.6,z),(1.0,height*.35,1.5),'snow','Snowy ridge crest')
        for x in [-10.8,10.8]:
            for z in [-7,-3,2,6]:
                rock(k,(x,.10,z),(.65,.23,1.2),'snow','Sculpted snow bank')
                k.cyl((x-.3,-.8,z),.10,1.3,'iceglow',5,0,'Hanging icicle')
        for y,width in [(.08,5.2),(.25,4.8),(.42,4.4)]:k.box((0,y,-8.5),(width,.17,1.4),'trim',.05,'Sanctuary stair')
        for x in [-1.4,0,1.4]:
            for h in [1.6,3.2,4.6]:
                k.pipe([(x-.55,h-.6,-9.2),(x,h+.2,-9.2),(x+.55,h-.6,-9.2)],.045,'gold','Carved portal tracery')
        for x in [-6.5,6.5]:lantern(k,x,1.15,-7.6)
    elif kind=='coliseum':
        for x in [-10,-7,-4,4,7,10]:
            masonry(k,x,-10.0,2.5,5)
            for xx in [-.8,.8]:k.box((x+xx,5.45,-10.0),(.65,.9,.9),'trim',.05,'Castle battlement')
        for x in [-9,-6,6,9]:
            k.arch(x,-10.7,2.0,4.1,mat='trim')
        for x in [-3.1,3.1]:
            k.column((x,0,-8.9),5.4)
            k.banner(x*.72,-8.2,'cloth',4.0)
        for side in [-1,1]:
            for z in [-4,3,6]:
                k.banner(side*10.95,z,'cloth',1.5)
        for side in [-1,1]:
            for z in [-6.2,6.0]:k.torch(side*8.5,z)
        for sign in [-1,1]:
            sword=k.box((sign*.35,4.8,-8.0),(.16,1.8,.12),'gold',.03,'Crossed sword crest')
            sword.rotation_euler.y=sign*.65
    elif kind=='dock':
        for side in [-1,1]:
            for z in [-6.8,0,6.8]:lantern(k,side*10.7,1.25,z)
        for side in [-1,1]:
            for z in [-6.5,6.4]:
                for j in range(2):
                    x=side*(9.0+j*.8)
                    k.box((x,.45,z),(.7,.9,.7),'wood',.045,'Salt worn cargo')
                    for dx in [-.28,.28]:k.box((x+dx,.45,z),(.07,.95,.74),'metal',.01,'Cargo iron brace')
        for z in [-7.8,7.8]:
            for x in range(-10,11):
                k.orb((x,.12,z),.045,'metal',name='Deck border rivet')
        for x,z,scale in [(-7.7,-13,.58),(7.7,-13.5,.54)]:
            for j in range(6):lantern(k,x-1.2*scale,.55,z-2+j*.7)

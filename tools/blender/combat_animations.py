"""Authored 30 Hz combat clips; seconds match the authoritative combat clock."""
import math
import bpy
from mathutils import Quaternion, Vector
from locomotion import CYCLES, DIRECTIONS, gait, planted

SKILLS = {
    'Tiagolas':['twin_cross','steel_step','blade_guard','blade_dance'],
    'Aurora':['shadow_bolt','corruption','curse_of_death','soul_reap'],
    'SirGura':['charge','cleave','second_wind','bladestorm'],
    'Charger':['holy_light','judgement','consecration','divine_dawn'],
    'Lulu':['aimed_shot','poison_arrow','multishot','arrow_rain'],
    'Teo':['rivet_shot','field_beacon','valve_burst','overload'],
    'Gandalfalo':['frost_lance','ice_shatter','glacial_armor','blizzard'],
}
PREPARES={'Aurora':['shadow_bolt','soul_reap'],'Charger':['holy_light','divine_dawn'],
          'Lulu':['aimed_shot','arrow_rain'],'Teo':['rivet_shot','valve_burst','overload'],
          'Gandalfalo':['frost_lance','blizzard']}
BASE={'idle':2.0,'run':.8,'dash':.8,'spin':.8,'guard':.8,'cross':.7,
      'cast':.7,'shoot':.72,'dual_attack':.72,'hit':.3,'death':1.1,'attack':.72}

def curve(seconds, keys):
    if seconds<=keys[0][0]:return keys[0][1]
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if seconds<=b:
            f=(seconds-a)/(b-a);f=f*f*(3-2*f)
            return x+(y-x)*f
    return keys[-1][1]

def author(rig,hero,height):
    clips=dict(BASE)
    clips.update({key:CYCLES[hero] for key in DIRECTIONS})
    clips['dash']=CYCLES[hero]
    clips.update({key:(.8 if key in ['blade_dance','bladestorm','steel_step','charge'] else .72) for key in SKILLS[hero]})
    clips.update({'prepare_'+key:1.0 for key in PREPARES.get(hero,[])})
    for key in ['steel_step','charge']:
        if key in clips:clips[key]=CYCLES[hero]
    rig.animation_data_create()
    def rotate(key,axis,value):
        b=rig.pose.bones.get(key)
        if b is None:return
        rest=b.bone.matrix_local.to_quaternion()
        b.rotation_quaternion=b.rotation_quaternion @ rest.inverted() @ Quaternion(Vector(axis),math.radians(value)) @ rest
    for clip,duration in clips.items():
        action=bpy.data.actions.new(clip);rig.animation_data.action=action
        count=round(duration*30)
        aliases={'dual_attack':'attack','shoot':'attack','cross':'twin_cross' if hero=='Tiagolas' else 'cleave',
                 'cast':SKILLS[hero][0], 'guard':{'Tiagolas':'blade_guard','SirGura':'second_wind'}.get(hero,'divine_dawn'),
                 'spin':'blade_dance' if hero=='Tiagolas' else 'bladestorm', 'dash':'steel_step' if hero=='Tiagolas' else 'charge'}
        motion=aliases.get(clip,clip)
        for frame in range(count+1):
            t=frame/count;s=t*duration;wave=math.sin(t*math.tau);bob=0
            for b in rig.pose.bones:
                b.rotation_mode='QUATERNION';b.rotation_quaternion=(1,0,0,0)
                b.location=(0,0,0);b.scale=(1,1,1)
            def p(key,axis,keys):rotate(key,axis,curve(s,keys))
            def x(key,keys):p(key,(1,0,0),keys)
            def z(key,keys):p(key,(0,0,1),keys)
            if clip=='idle':
                rotate('Spine2',(1,0,0),wave*.8);rotate('Head',(0,0,1),wave*.6);bob=wave*.0015
            elif clip in DIRECTIONS or motion in ['steel_step','charge']:
                for side,sign in [('Left',1),('Right',-1)]:
                    stride=wave*sign
                    swing={'Tiagolas':8,'Aurora':3,'SirGura':5,'Charger':4,'Lulu':3,'Teo':3,'Gandalfalo':3}[hero]
                    rotate(side+'Arm',(1,0,0),-stride*swing)
                rotate('Spine2',(1,0,0),9 if motion in ['steel_step','charge'] else (1 if clip=='backpedal' else 4))
                rotate('Spine2',(0,0,1),wave*(1.5 if hero in ['Aurora','Lulu','Teo'] else 2.5))
            elif clip=='hit':
                rotate('Spine2',(1,0,0),-math.sin(t*math.pi)*12)
                rotate('Head',(1,0,0),math.sin(t*math.pi)*5)
            elif clip=='death':
                f=min(1,t/.8);f=f*f*(3-2*f)
                rotate('Hips',(1,0,0),-82*f);bob=-(rig.data.bones['Hips'].head_local.z/height-.14)*f
            elif motion in ['blade_dance','bladestorm']:
                rotate('Hips',(0,0,1),t*360)
                rotate('RightArm',(1,0,0),-24)
                rotate('RightArm',(0,1,0),-18)
                rotate('LeftArm',(1,0,0),-22 if hero=='Tiagolas' else -8)
                rotate('LeftArm',(0,1,0),18 if hero=='Tiagolas' else 0)
                rotate('Spine2',(1,0,0),5);bob=.004*math.sin(t*math.tau*2)
            elif clip.startswith('prepare_'):
                skill=clip.removeprefix('prepare_')
                if hero=='Gandalfalo':
                    aim=-22 if skill=='frost_lance' else -34
                    x('RightArm',[(0,0),(.35,aim*.75),(.8,aim),(1,aim)])
                    x('LeftArm',[(0,0),(.45,-15 if skill=='frost_lance' else -45),(1,-15 if skill=='frost_lance' else -45)])
                    rotate('LeftHand',(0,0,1),-12*min(1,t*3))
                    rotate('Head',(1,0,0),-4*min(1,t*2))
                elif hero=='Aurora':
                    aim=-58 if skill=='soul_reap' else -44
                    x('RightArm',[(0,0),(.35,aim*.75),(.8,aim),(1,aim)])
                    x('LeftArm',[(0,0),(.6,-28 if skill=='soul_reap' else -12),(1,-28 if skill=='soul_reap' else -12)])
                    rotate('Spine2',(0,0,1),-6*min(1,t*3))
                elif hero=='Charger':
                    left=-60 if skill=='divine_dawn' else -40
                    right=-35 if skill=='divine_dawn' else -18
                    x('LeftArm',[(0,0),(.35,left*.75),(.8,left),(1,left)])
                    x('RightArm',[(0,0),(.6,right),(1,right)])
                    rotate('Head',(1,0,0),-5*min(1,t*2))
                elif hero=='Lulu':
                    aim=-80 if skill=='arrow_rain' else -55
                    for side in ['Left','Right']:x(side+'Arm',[(0,0),(.35,aim*.8),(.8,aim),(1,aim)])
                    rotate('Spine2',(0,0,1),-8*min(1,t*2))
                elif hero=='Teo':
                    if skill=='rivet_shot':
                        x('RightArm',[(0,0),(.4,-45),(.8,-64),(1,-64)])
                        x('RightForeArm',[(0,0),(.6,-15),(1,-15)])
                    elif skill=='valve_burst':
                        z('RightForeArm',[(0,0),(.4,-28),(.8,-18),(1,-18)])
                        x('LeftArm',[(0,0),(.6,-12),(1,-12)])
                    else:
                        x('LeftArm',[(0,0),(.5,-30),(1,-30)])
                        x('RightArm',[(0,0),(.5,-22),(1,-22)])
                        rotate('Spine2',(0,0,1),math.sin(t*math.tau*2)*2)
                bob=-.006*math.sin(t*math.pi*.5)
            elif motion=='attack':
                if hero=='Tiagolas':
                    x('RightArm',[(0,8),(.065,18),(.12,-48),(.22,-28),(.52,0),(.72,0)])
                    x('LeftArm',[(0,0),(.20,16),(.30,-48),(.40,-24),(.65,0),(.72,0)])
                    z('Spine2',[(0,-4),(.12,13),(.25,2),(.30,-13),(.6,0)])
                    z('RightForeArm',[(0,0),(.12,-16),(.45,0)])
                    z('LeftForeArm',[(0,0),(.30,16),(.65,0)])
                    x('Spine',[(0,0),(.065,-3),(.12,6),(.23,1),(.30,5),(.6,0)])
                    x('RightHand',[(0,0),(.12,-7),(.25,4),(.52,0)])
                    x('LeftHand',[(0,0),(.30,-7),(.43,4),(.65,0)])
                elif hero in ['SirGura','Charger']:
                    x('RightArm',[(0,0),(.07,22),(.14,-55),(.24,-40),(.42,-10),(.66,0)])
                    x('RightForeArm',[(0,0),(.07,-24),(.14,-6),(.26,6),(.6,0)])
                    x('LeftArm',[(0,0),(.10,-16),(.26,-12),(.62,0)])
                    x('LeftForeArm',[(0,0),(.12,-10),(.62,0)])
                    z('Spine2',[(0,0),(.075,-8),(.16,12),(.32,6),(.65,0)])
                    x('Spine',[(0,0),(.14,5),(.38,2),(.65,0)])
                elif hero=='Lulu':
                    x('LeftArm',[(0,0),(.065,-55),(.22,-54),(.40,-38),(.72,0)])
                    x('RightArm',[(0,0),(.065,-55),(.105,-45),(.24,-50),(.72,0)])
                    z('RightForeArm',[(0,0),(.065,-13),(.105,5),(.32,0)])
                    z('Spine2',[(0,0),(.065,-6),(.15,2),(.5,0)])
                elif hero=='Gandalfalo':
                    x('RightArm',[(0,0),(.065,-18),(.13,-30),(.3,-15),(.65,0)])
                    x('LeftArm',[(0,0),(.08,-12),(.22,-20),(.65,0)])
                    z('Spine2',[(0,0),(.10,4),(.35,1),(.65,0)])
                elif hero=='Teo':
                    x('RightArm',[(0,0),(.065,-56),(.105,-46),(.2,-52),(.4,-34),(.72,0)])
                    x('RightForeArm',[(0,0),(.065,-12),(.105,2),(.22,-10),(.55,0)])
                    x('Spine2',[(0,0),(.065,1),(.11,-4),(.3,0)])
                else:
                    x('RightArm',[(0,0),(.065,-44),(.12,-57),(.28,-32),(.65,0)])
                    x('LeftArm',[(0,0),(.1,-12),(.25,-17),(.65,0)])
                    z('Spine2',[(0,0),(.065,-4),(.15,6),(.6,0)])
            elif motion in ['frost_lance','ice_shatter','glacial_armor','blizzard']:
                if motion=='frost_lance':
                    x('RightArm',[(0,-22),(.10,-38),(.28,-20),(.72,0)])
                    x('LeftArm',[(0,-15),(.10,-25),(.40,-10),(.72,0)])
                    z('Spine2',[(0,-3),(.12,6),(.65,0)])
                elif motion=='ice_shatter':
                    x('LeftArm',[(0,-25),(.09,-52),(.22,-35),(.72,0)])
                    z('LeftHand',[(0,-22),(.10,22),(.45,0)])
                    x('RightArm',[(0,-8),(.15,-17),(.72,0)])
                elif motion=='glacial_armor':
                    x('LeftArm',[(0,-8),(.15,-30),(.4,-20),(.72,0)])
                    z('LeftForeArm',[(0,0),(.18,-28),(.4,-20),(.72,0)])
                    x('RightArm',[(0,-4),(.18,-18),(.72,0)])
                    x('Head',[(0,0),(.2,6),(.72,0)])
                else:
                    x('RightArm',[(0,-34),(.12,-48),(.38,-28),(.72,0)])
                    x('LeftArm',[(0,-45),(.12,-62),(.38,-40),(.72,0)])
                    x('Head',[(0,-4),(.15,-8),(.72,0)])
                    z('Spine2',[(0,-4),(.14,5),(.65,0)])
            elif motion in ['twin_cross','cleave']:
                x('RightArm',[(0,-46),(.08,-65),(.25,-36),(.7,0)])
                z('RightForeArm',[(0,-20),(.12,-30),(.7,0)])
                x('LeftArm',[(0,-42 if hero=='Tiagolas' else -14),(.09,-62 if hero=='Tiagolas' else -22),(.7,0)])
                z('LeftForeArm',[(0,18 if hero=='Tiagolas' else 0),(.13,28 if hero=='Tiagolas' else 0),(.7,0)])
                z('Spine2',[(0,12),(.12,22),(.7,0)])
            elif motion in ['blade_guard','second_wind']:
                x('LeftArm',[(0,-28),(.16,-42),(.45,-32),(.8,0)])
                x('RightArm',[(0,-24 if hero=='Tiagolas' else -8),(.16,-40 if hero=='Tiagolas' else -28),(.8,0)])
                rotate('Spine2',(1,0,0),math.sin(t*math.pi)*-4)
            elif motion in ['shadow_bolt','corruption','curse_of_death','soul_reap']:
                aim={'shadow_bolt':-44,'corruption':-24,'curse_of_death':-36,'soul_reap':-58}[motion]
                x('RightArm',[(0,aim),(.10,aim-18),(.28,aim*.7),(.72,0)])
                x('LeftArm',[(0,-28 if motion=='soul_reap' else -8),(.12,-50 if motion=='soul_reap' else -18),(.72,0)])
                z('Spine2',[(0,-6),(.12,12 if motion=='soul_reap' else 7),(.65,0)])
                if motion=='curse_of_death':z('RightHand',[(0,0),(.13,-30),(.5,0)])
                if motion=='corruption':z('RightHand',[(0,0),(.12,25),(.5,0)])
            elif motion in ['holy_light','judgement','consecration','divine_dawn']:
                if motion=='holy_light':
                    x('LeftArm',[(0,-40),(.1,-54),(.35,-35),(.72,0)])
                    x('RightArm',[(0,-18),(.1,-30),(.72,0)])
                elif motion=='judgement':
                    x('RightArm',[(0,-46),(.12,-70),(.32,-40),(.72,0)])
                    z('Spine2',[(0,-5),(.14,12),(.65,0)])
                elif motion=='consecration':
                    x('RightArm',[(0,12),(.12,28),(.35,8),(.72,0)])
                    x('Spine2',[(0,12),(.12,20),(.65,0)])
                    rotate('RightLeg',(1,0,0),math.sin(t*math.pi)*14)
                    bob=-.025*math.sin(t*math.pi)
                else:
                    x('LeftArm',[(0,-60),(.12,-72),(.45,-45),(.72,0)])
                    x('RightArm',[(0,-35),(.12,-50),(.72,0)])
                    x('Head',[(0,-6),(.3,-8),(.72,0)])
            elif motion in ['aimed_shot','poison_arrow','multishot','arrow_rain']:
                aim=-80 if motion=='arrow_rain' else -55
                for side in ['Left','Right']:
                    x(side+'Arm',[(0,aim),(.055,aim+9),(.16,aim),(.38,aim*.7),(.72,0)])
                z('Spine2',[(0,-8),(.08,5 if motion=='multishot' else 1),(.6,0)])
                if motion=='multishot':z('Hips',[(0,0),(.12,5),(.35,-5),(.72,0)])
            elif motion in ['rivet_shot','field_beacon','valve_burst','overload']:
                if motion=='rivet_shot':
                    x('RightArm',[(0,-64),(.06,-48),(.18,-60),(.72,0)])
                    x('RightForeArm',[(0,-15),(.06,5),(.18,-12),(.6,0)])
                    x('Spine2',[(0,0),(.07,-6),(.4,0)])
                elif motion=='field_beacon':
                    x('LeftArm',[(0,-20),(.16,28),(.35,18),(.72,0)])
                    x('Spine2',[(0,5),(.18,16),(.72,0)])
                    bob=-.025*math.sin(t*math.pi)
                elif motion=='valve_burst':
                    z('RightForeArm',[(0,-18),(.15,24),(.35,-4),(.72,0)])
                    x('LeftArm',[(0,-12),(.12,-28),(.72,0)])
                    x('Spine2',[(0,0),(.08,-7),(.4,0)])
                else:
                    x('LeftArm',[(0,-30),(.14,-46),(.4,-34),(.72,0)])
                    x('RightArm',[(0,-22),(.12,-40),(.72,0)])
                    rotate('Spine2',(0,0,1),math.sin(t*math.tau*3)*3*(1-t))
            moving=clip in DIRECTIONS or motion in ['steel_step','charge']
            if moving:
                bob=gait(rig,hero,height,t,clip if clip in DIRECTIONS else 'run')
            elif clip not in ['death'] and motion not in ['blade_dance','bladestorm']:
                # A little knee flexion gives planted poses room to shift weight.
                bob=min(0,bob)-.009*math.sin(t*math.pi)**2
                planted(rig,height,bob)
            hips=rig.pose.bones['Hips']
            hips.location=hips.bone.matrix_local.to_quaternion().inverted() @ Vector((0,0,bob*height))
            for b in rig.pose.bones:
                b.keyframe_insert('rotation_quaternion',frame=frame,group=b.name)
                if b==hips:b.keyframe_insert('location',frame=frame,group=b.name)
        track=rig.animation_data.nla_tracks.new();track.name=clip;track.strips.new(clip,0,action)
    rig.animation_data.action=None
    for b in rig.pose.bones:b.rotation_quaternion=(1,0,0,0);b.location=(0,0,0)
    return list(clips)

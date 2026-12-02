"""Grounded in-place gaits with two-bone leg IK and authored contact phases.

Blender authoring coordinates: -Y forward, +X character left, +Z up.
Only rotations and pelvis translation are keyed; bone lengths stay constant.
"""
import math
from mathutils import Vector, Quaternion

DIRECTIONS = {'run':(0,-1,0), 'backpedal':(0,1,0),
              'strafe_left':(1,0,0), 'strafe_right':(-1,0,0)}
CYCLES = {'Tiagolas':20/30, 'Aurora':15/30, 'SirGura':20/30, 'Charger':20/30,
          'Lulu':20/30, 'Teo':19/30, 'Gandalfalo':20/30, 'Jefferson':30/30}


def set_world_rotation(bone, rotation, parent_rotation):
    rest=bone.bone.matrix_local.to_quaternion()
    parent_rest=bone.parent.bone.matrix_local.to_quaternion() if bone.parent else Quaternion()
    bone.rotation_quaternion=rest.inverted() @ parent_rest @ parent_rotation.inverted() @ rotation


def leg_ik(rig, side, ankle, pelvis, foot_pitch=0):
    upper=rig.pose.bones[side+'UpLeg'];lower=rig.pose.bones[side+'Leg'];foot=rig.pose.bones[side+'Foot']
    hip=upper.bone.head_local+pelvis
    a=(upper.bone.tail_local-upper.bone.head_local).length
    b=(lower.bone.tail_local-lower.bone.head_local).length
    delta=ankle-hip
    distance=min(a+b-.00001,max(.0001,delta.length))
    direction=delta.normalized()
    # Knees keep pointing forward even during a lateral step or backpedal.
    pole=Vector((0,-1,0));pole=(pole-direction*pole.dot(direction)).normalized()
    along=(a*a-b*b+distance*distance)/(2*distance)
    knee=hip+direction*along+pole*math.sqrt(max(0,a*a-along*along))
    rotations=[]
    for bone,target in [(upper,knee-hip),(lower,ankle-knee)]:
        rest_direction=(bone.bone.tail_local-bone.bone.head_local).normalized()
        rotations.append(rest_direction.rotation_difference(target.normalized()) @ bone.bone.matrix_local.to_quaternion())
    hip_rotation=rig.pose.bones['Hips'].rotation_quaternion
    # Hips is the root bone; its local rest orientation is included here.
    hip_rotation=rig.data.bones['Hips'].matrix_local.to_quaternion() @ hip_rotation
    set_world_rotation(upper,rotations[0],hip_rotation)
    set_world_rotation(lower,rotations[1],rotations[0])
    world_foot=Quaternion(Vector((1,0,0)),math.radians(foot_pitch)) @ foot.bone.matrix_local.to_quaternion()
    set_world_rotation(foot,world_foot,rotations[1])


def gait(rig, hero, height, phase, direction):
    """Return pelvis Z offset; keep a support foot still against world motion."""
    phase%=1
    boss=hero=='Jefferson';child=hero=='Aurora'
    speed=1.35 if boss else 3.0
    contact=.60 if boss else (.27 if child else .34)
    cycle=CYCLES[hero]
    travel=speed*cycle*contact
    axis=Vector(DIRECTIONS[direction])
    dip=.045 if boss else (.090 if child else .063)
    bob=-dip+(.006 if boss else .009)*(1-math.cos(phase*math.tau*2))*.5
    pelvis=Vector((0,0,bob*height))
    for side,offset in [('Left',0),('Right',.5)]:
        p=(phase+offset)%1
        base=rig.data.bones[side+'Foot'].head_local.copy()
        lift=0;pitch=0
        if p<=contact:
            # Relative movement cancels the body's forward motion during stance.
            base+=axis*(travel*.5-speed*cycle*p)
        else:
            swing=(p-contact)/(1-contact)
            smooth=swing*swing*(3-2*swing)
            base+=axis*(-travel*.5+travel*smooth)
            lift=math.sin(swing*math.pi)**1.3*(.040 if boss else .072)*height
            pitch=math.sin(swing*math.tau)*10
        base.z+=lift
        leg_ik(rig,side,base,pelvis,pitch)
    return bob


def planted(rig, height, bob):
    """Compensate body anticipation/recoil without pushing boots into the floor."""
    pelvis=Vector((0,0,min(0,bob)*height))
    for side in ['Left','Right']:
        leg_ik(rig,side,rig.data.bones[side+'Foot'].head_local.copy(),pelvis)

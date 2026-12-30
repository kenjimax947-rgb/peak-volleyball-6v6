"""Author five right-handed volleyball attacks on the editable 09 armature.

Run inside Blender on 农林队.blend. The keyed directions below are original
poses in the game's coordinates (+Y up, -Z to the net). The timeline carries
the jump for inspection. In Godot the motor supplies the flight instead.
"""
from pathlib import Path
import sys, json, gzip
from math import radians, sqrt, sin, pi
import bpy
from mathutils import Matrix, Vector, Quaternion

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import BONES, PARENTS, C, RIG, matrix

TAKES = ('spike', 'tip', 'power', 'cut', 'round')
TITLES = ('高肘拉弓', '单手轻吊', '转髋重扣', '切腕斜线', '绕臂鞭打')
START = 2
SAMPLES = 66
IMPACT = 26
X,Y,Z = (Vector(v) for v in ((1,0,0),(0,1,0),(0,0,1)))

def smooth(a,b,x):
    u=max(0.,min(1.,(x-a)/(b-a)))
    return u*u*(3-2*u)

def curve(t, keys):
    """Smooth, time-aware Hermite tangents with stationary extrema."""
    if t<=keys[0][0]:return list(keys[0][1:])
    if t>=keys[-1][0]:return list(keys[-1][1:])
    n=next(k for k in range(1,len(keys)) if keys[k][0]>=t)
    a,b=keys[n-1],keys[n]
    h=b[0]-a[0]
    u=(t-a[0])/h
    def slope(k,d):
        if k==0 or k==len(keys)-1:return 0.
        p,q,r=keys[k-1:k+2]
        v,w=(q[d]-p[d])/(q[0]-p[0]),(r[d]-q[d])/(r[0]-q[0])
        return 2*v*w/(v+w) if v*w>0 else 0.
    return [a[d]+(b[d]-a[d])*u*u*(3-2*u)+h*u*(1-u)*((1-u)*slope(n-1,d)-u*slope(n,d))
            for d in range(1,len(a))]

def rot(x=0,y=0,z=0):
    return Matrix.Rotation(radians(z),3,'Z') @ Matrix.Rotation(radians(x),3,'X') @ Matrix.Rotation(radians(y),3,'Y')

def transform(pos,basis):
    m=basis.to_4x4()
    m.translation=pos
    return m

def aim(direction,ref=X):
    y=-direction.normalized()
    z=ref.cross(y)
    if z.length_squared<1.e-5:z=Z.cross(y)
    z.normalize()
    x=y.cross(z)
    return Matrix((x,y,z)).transposed()

# Time measured in frames around contact. The hips precede the chest through
# the turn. The trailing shoulder stays low until the guide arm comes down.
#     f   pelvis y   z    hip yaw  torso pitch/yaw/roll  gaze pitch  R shrug
BODY=[
 (-26,.865,.05,    0,-10,  0,  0,  5, 0),
 (-23,.881,.024,  -2, -7, -5, -1, 13, 0),
 (-20,.841,.04,    4,-13,  5,  2, 20, 0),
 (-17,.774,.086, -12,-25, -9, -3, 24, 0),
 (-15,.673,.123, -21,-33,-17, -5, 29, 0),
 (-14,.715,.098, -24,-24,-21, -6, 30, 0),
 (-12,.91,.022, -26, -7,-26, -5, 36, .005),
 (-10,.93,.03,   -27,  4,-30, -6, 37, .004),
 ( -7,.932,.026, -25,  8,-40, -7, 31, .004),
 ( -5,.932,.026, -16, 10,-46, -7, 30, .008),
 ( -4,.932,.026,  -9,  9,-44, -6, 29, .011),
 ( -3,.932,.026,  -1,  7,-37, -4, 28, .015),
 ( -2,.932,.026,   5,  3,-25,  1, 27, .021),
 ( -1,.932,.026,  10, -1,-10,  7, 24, .027),
 (  0,.932,.026,  14, -8,  5, 10, 18, .030),
 (  1,.932,.025,  18,-15, 19, 13, 11, .024),
 (  3,.932,.021,  22,-25, 33, 10,  1, .004),
 (  5,.931,.024,  21,-27, 38,  7, -4, 0),
 (  8,.927,.032,  14,-20, 26,  3, -5, 0),
 ( 10,.921,.037,   8,-15, 16,  2, -4, 0),
 ( 12,.886,.044,   2,-15,  6,  0, -2, 0),
 ( 15,.688,.118,  -3,-28, -4, -3,  3, 0),
 ( 18,.752,.103,  -4,-21, -5, -2,  6, 0),
 ( 23,.87,.054,    1, -9,  1,  1,  7, 0),
 ( 28,.858,.056,   0,-10,  0,  0,  5, 0),
 ( 36,.865,.05,    0,-10,  0,  0,  5, 0),
]

# Positions of the ankles. Drive off the right step, close with the left,
# extend through the toes, fold behind the hips and swing the legs through.
#   f   left x,y,z   toe   right x,y,z   toe
FEET=[
 (-26,-.19,.099,.11,0,    .19,.099,.00,0),
 (-23,-.15,.117,-.20,4,   .15,.147,.247,-24),
 (-21,-.14,.099,-.23,0,   .14,.244,.35,-48),
 (-19,-.13,.114,-.047,-5, .15,.203,-.084,-11),
 (-17,-.125,.198,.339,-40, .134,.11,-.268,9),
 (-15,-.159,.126,-.105,-6, .146,.099,.068,0),
 (-14,-.166,.099,-.151,0, .145,.099,.108,0),
 (-12,-.15,.129,-.094,-10,.149,.152,.139,-16),
 (-10,-.159,.128,.013,-29,.151,.164,.223,-35),
 ( -7,-.148,.203,.21,-41, .154,.282,.38,-50),
 ( -4,-.147,.309,.32,-51, .163,.405,.441,-60),
 ( -2,-.144,.30,.344,-51, .158,.369,.389,-57),
 (  0,-.143,.255,.337,-45, .145,.251,.29,-41),
 (  3,-.15,.203,.266,-36, .146,.161,-.024,-28),
 (  5,-.157,.174,.221,-29, .15,.141,-.135,-18),
 (  9,-.161,.132,.149,-19, .168,.128,-.09,-11),
 ( 12,-.174,.118,.087,-7, .182,.11,-.039,-4),
 ( 15,-.178,.099,.081,0,  .187,.099,-.041,0),
 ( 19,-.181,.099,.088,0,  .186,.099,-.032,0),
 ( 26,-.19,.099,.11,0,    .19,.099,.00,0),
]

def legs(bones,pelvis,f,drive):
    row=curve(f,FEET)
    sweep=drive*smooth(-11,-4,f)*(1-smooth(1,8,f))
    # Counterbalance the shoulder turn with a staggered knee drive. The
    # trailing shoe folds first, then comes through to catch the landing.
    load=smooth(-12,-5,f)*(1.-smooth(-5,1,f))
    kick=smooth(-4,2,f)*(1.-smooth(2,10,f))
    push=smooth(-2,4,f)*(1.-smooth(4,11,f))
    for i,side in enumerate((-1,1)):
        base=pelvis.translation + pelvis.to_3x3() @ (X*(.102*side))
        foot=Vector(row[4*i:4*i+3])
        foot.y+=sweep*.036+load*(.033+.018*side)+.017*kick
        foot.z+=sweep*.044+side*(.043*load-(.054+.026*drive)*kick)
        foot.x+=side*(.031*load+.018*kick)+.029*push
        aim_to=foot-base
        d=min(.8708,aim_to.length)
        u=aim_to.normalized()
        knee=Vector((.205*side-.095*load+.088*kick,.0,-1))
        cross=(knee-u*knee.dot(u)).normalized()
        along=(.445**2-.426**2+d*d)/(2*d)
        joint=base+along*u+cross*sqrt(max(0,.445**2-along**2))
        sole=base+u*d
        toe=row[4*i+3]-5.4*load+side*7.5*kick
        yaw=-side*10-9*load+13*push
        bones.extend([transform(base,aim(joint-base)),transform(joint,aim(sole-joint)),
                      transform(sole,rot(toe,yaw,side*(3.6*sweep+3*push)))])

# Direction of the upper arm and forearm in court space. These are not
# hand positions. The elbow always belongs to a .313 m upper arm and the
# wrist to a .287 m forearm. Both arms start with the same penultimate step.
START_ARM=[
 (-26, .37,-.93,.01, -.05,-.48,-.88),
 (-23, .22,-.86,-.48,-.13,.19,-.97),
 (-21, .21,-.9,-.38, -.05,-.10,-.98),
 (-19, .15,-.864,.47, .09,-.984,-.063),
 (-17, .181,-.205,.973, .07,-.335,.92),
 (-16, .139,-.447,.878,-.01,-.55,.817),
 (-15, .158,-.752,.64,-.023,-.871,.491),
 (-14, .174,-.933,.307,-.021,-.994,.100),
 (-13, .172,-.96,-.207,-.042,-.888,-.456),
 (-12, .169,-.792,-.576,-.083,-.598,-.795),
]
GUIDE=[
 (-11,-.113,-.462,-.875, .107,-.226,-.96),
 (-10,-.045,-.043,-.997, .146,.173,-.97),
 # Guide palm travels up the line of sight, then folds into the ribs.
 ( -8,-.09,.65,-.75,  .075,.82,-.57),
 ( -6,-.07,.82,-.57,  .094,.88,-.46),
 ( -5,-.11,.76,-.64,  .145,.87,-.47),
 ( -4,-.22,.55,-.81,  .23,.85,-.48),
 ( -3,-.32,.08,-.94,  .39,.76,-.54),
 ( -2,-.36,-.58,-.73, .56,.54,-.63),
 ( -1,-.29,-.93,-.23, .58,.37,-.72),
 (  0,-.23,-.96,.18,  .54,.24,-.8),
 (  2,-.25,-.89,.38,  .22,.045,-.974),
 (  4,-.43,-.85,.30, -.25,-.36,-.90),
 (  7,-.59,-.79,.17, -.43,-.78,-.445),
 ( 10,-.55,-.81,.18, -.32,-.80,-.505),
 ( 12,-.52,-.84,.19, -.23,-.78,-.57),
 ( 15,-.50,-.84,.23, -.15,-.87,-.43),
 ( 21,-.31,-.93,.19,  .12,-.55,-.82),
 ( 27,-.37,-.93,.01,  .05,-.48,-.88),
]
DRAW=[
 (-11,.292,-.426,-.85, .03,-.188,-.96),
 (-10,.47,-.049,-.879,  .085,.239,-.965),
 ( -9,.67,.22,-.71,  .11,.76,-.63),
 # Fold the forearm towards the ear before the elbow drives forward.
 ( -8,.84,.34,-.41,  -.25,.91,-.31),
 ( -7,.91,.395,.12,  -.48,.86,-.175),
 ( -6,.84,.39,.38,   -.56,.826,-.048),
 ( -5,.76,.38,.53,   -.59,.80,.11),
 ( -4,.73,.545,.405, -.565,.764,.315),
 ( -3,.655,.735,.123,-.43,.57,.704),
 ( -2,.49,.828,-.277,-.238,.485,.842),
 ( -1,.387,.856,-.34,-.052,.958,.277),
 (  0,.258,.94,-.217,.145,.943,-.298),
]
CIRCLE=[
 (-11,.32,-.47,-.814,.04,-.12,-.98),
 (-10,.53,-.37,-.75, .16,-.36,-.91),
 ( -9,.795,-.34,-.46, .346,-.702,-.57),
 ( -8,.97,-.18,-.05, .43,-.90,-.034),
 ( -7,.95,.053,.298, .36,-.76,.519),
 ( -6,.872,.237,.427, .22,-.35,.91),
 ( -5,.79,.37,.487, -.036,.20,.978),
 ( -4,.763,.478,.43, -.206,.504,.84),
 ( -3,.74,.64,.16,  -.32,.56,.764),
 ( -2,.635,.704,-.315,-.18,.41,.89),
 ( -1,.402,.809,-.431,-.06,.91,.397),
 (  0,.231,.947,-.217,.17,.942,-.296),
]
SWEEP=[
 (  1,.286,.86,-.43,.026,.736,-.675),
 (  2,.192,.653,-.722,-.188,.276,-.941),
 # Decelerate down and across, keeping the elbow clear of the chest.
 (  3,.04,.14,-.99,   -.45,-.45,-.771),
 (  4,-.067,-.32,-.95,-.62,-.68,-.399),
 (  5,-.14,-.653,-.74,-.65,-.749,-.117),
 (  7,-.19,-.866,-.46,-.59,-.78,.206),
 (  9,-.072,-.967,-.244,-.47,-.855,.202),
 ( 12,.255,-.96,-.124,-.15,-.946,-.29),
 ( 15,.397,-.912,.13, .01,-.86,-.50),
 ( 18,.45,-.84,.286,.12,-.86,-.486),
 ( 22,.34,-.923,.177,-.135,-.53,-.83),
 ( 27,.37,-.93,.01,-.05,-.48,-.88),
]
PLACE=[
 (  1,.20,.879,-.43,.033,.788,-.613),
 (  2,.223,.804,-.551,-.025,.55,-.841),
 (  3,.32,.617,-.722,-.102,.26,-.965),
 (  5,.45,.18,-.88,-.257,-.22,-.943),
 (  7,.56,-.398,-.725,-.28,-.35,-.887),
 (  9,.48,-.762,-.434,-.246,-.35,-.9),
 ( 12,.38,-.92,.01,-.125,-.593,-.80),
]+SWEEP[-4:]

def arm(bones,base,keys,f,side,kind):
    drive,soft,cut = (float(kind==s) for s in ('power','tip','cut'))
    # The guide elbow comes down ahead of the hitting shoulder. A roll
    # hangs longer above the net; a hard drive accelerates after the elbow.
    power_window=smooth(-9,-3,f)*(1.-smooth(-3,0,f))
    recoil=smooth(0.,4.,f)*(1.-smooth(7.,15.,f))
    lag=(.32*drive+.48*soft-.15*cut)*power_window
    row=curve(f-lag+recoil*(.54*drive-.53*soft) if side>0 else f+.58*power_window,keys)
    a,b=Vector(row[:3]).normalized(), Vector(row[3:6]).normalized()
    load=smooth(-12,-6,f)*(1-smooth(-4,0,f))
    release=smooth(.0,3.4,f)*(1-smooth(7,15,f))
    if side>0:
        a=rot(-4*load*drive, -12*load*drive+14*release*cut, 9*load*cut)@a
        b=rot(-13*load*soft+7*load*drive,-14*load*cut+21*release*cut,-8*load*cut)@b
    else:
        a=rot(-6*load*drive+8*release*cut,-6*load*cut,-6*load*soft)@a
        b=rot(7*load*soft,6*load*cut,7*load*drive)@b
        # Keep the tracking hand extended longer on the roll shot. For
        # the drive the elbow pulls back and the palm turns to the ribs.
        pull=smooth(-4,.0,f)*(1.-smooth(1,8,f))
        a=rot(-7*pull*drive,0,5*pull*cut)@a
        b=rot(6*pull*drive,-9*pull*drive,5*pull*soft)@b
    joint=base+.313*a
    wrist=joint+.287*b
    if side>0:
        # The hand trails the elbow through the cocking phase, opens and
        # flexes over the ball, then unwinds towards the opposite hip.
        flex,=curve(f,[(-26,0),(-16,-6),(-11,6),(-7,3),(-3,14),(-1,5),
                       (0,-6+5*soft),(1,-24+19*soft),(2,-32+25*soft),
                       (4,-22+14*soft),(7,-9),(12,4),(23,0)])
        # Flex towards the floor before the arm crosses the body.
        finger=rot(flex,0,-6*load-11*release*(1-soft))@b
    else:
        finger=rot(-5*load,0,4*release)@b
    bones.extend([transform(base,aim(a)),transform(joint,aim(b)),transform(wrist,aim(finger))])

def pose(f,kind):
    drive,soft,cut=(float(kind==s) for s in ('power','tip','cut'))
    load=smooth(-13,-6,f)*(1-smooth(-4,.0,f))
    follow=smooth(.0,4,f)*(1-smooth(7,15,f))
    contact=smooth(-4,.0,f)*(1-smooth(.0,4,f))
    y,z,yaw,pitch,turn,bank,gaze,shrug=curve(f,BODY)
    yaw+=(-6*drive+4*soft)*load+(4*cut-9*soft)*follow
    pitch+=4*drive*load+(-5*drive+15*soft)*follow+2*soft*contact
    turn+=(-9*drive+10*soft-5*cut)*load+(7*drive+9*cut-25*soft)*follow-4*cut*contact
    bank+=-3*drive*load+(2*drive-6*soft)*follow
    # Weight transfer through the penultimate right step, the block
    # step of the left foot and a staggered two-foot landing.
    shift,roll=curve(f,[(-26,.015,0),(-21,-.042,-2),(-17,.047,2.4),(-15,.031,1.1),
        (-13,-.012,-1.1),(-8,-.018,-2.3),(-3,-.01,-1.7),(0,.004,.1),
        (5,.018,2.3),(10,.023,2.6),(14,.035,3.),(18,-.019,-1.5),(26,.011,.2)])
    pitch+=2.5*load-1.6*contact+(2.+4.*cut)*follow
    turn+=-3.5*load+(4.*drive-9.*cut)*follow
    bank+=1.6*contact-1.9*load
    gaze+=3.2*load+2.8*contact-3.5*follow
    location=Vector((shift,y,z))
    pelvis=transform(location,rot(-4*follow,yaw,bank*.19+roll))
    chest=transform(location,rot(pitch,turn,bank))
    tracking=smooth(-11,-3,f)*(1.-smooth(-3,1,f))
    head=transform(chest@Vector((0,.706,-.02)),rot(gaze+3.2*tracking,turn*.115-3*load+4*follow-3.4*tracking,bank*.27))
    bones=[pelvis,chest,head]
    left=chest@Vector((-.199,.517+.034*load-.009*contact,-.008-.014*load))
    right=chest@Vector((.2,.517+shrug+.003*contact,-.008+.027*load-.011*follow))
    left_keys=[(t,-x,v,w,-i,j,k) for t,x,v,w,i,j,k in START_ARM]+GUIDE
    arm(bones,left,left_keys,f,-1,kind)
    primary=START_ARM+(CIRCLE if kind=='round' else DRAW)+(PLACE if kind=='tip' else SWEEP)
    arm(bones,right,primary,f,1,kind)
    legs(bones,pelvis,f,drive)
    grip,=curve(f,[(-26,.34),(-17,.24),(-10,.18),(-6,.195),(-2,.012),(0,0.),
                   (2,.115+.078*drive),(7,.297),(18,.337),(26,.32)])
    return bones,grip

def axial_roll(frames,kind):
    """Parallel transport avoids a 180-degree flip when the elbow opens.
    Set palm direction only at anatomical landmarks and interpolate twist.
    """
    for k in (3,4,5,6,7,8):
        old=None
        span=[]
        for bones,curl in frames:
            m=bones[k].to_3x3()
            if old:
                q=old.col[1].rotation_difference(m.col[1])
                m=q.to_matrix() @ old
            span.append(m)
            old=m
        hints=[(-26,X),(-15,X),(-11,X)]
        if k in (3,4,5):
            hints.extend([(-6,Vector((1.,-.12,.42))),(-2,X),(1,X),(9,X)])
        elif k==6:
            hints.extend([(-7,Vector((.6,-.7,.6))),(-3,Vector((.48,-.71,.47))),
                          (0,X),(3,X),(8,X)])
        elif k==7:
            hints.extend([(-7,Vector((1,-.3,.26))),(-3,Vector((1,-.41,.26))),
                          (0,Vector((.61,.26,.69)))])
            if kind=="tip":hints.extend([(2,Vector((1,.22,.0))),(8,Vector((.48,-.92,0)))])
            else:hints.extend([(2,Vector((.59,.76,.18))),(4,Vector((.87,-.21,-.47))),
                               (8,Vector((.87,0,.55))),(10,Vector((.94,.0,.32)))])
        else:
            side={'spike':.09,'cut':.55,'power':-.07,'tip':.28,'round':.08}[kind]
            hints.extend([(-7,Vector((1,-.15,.35))),(-3,Vector((.76,-.63,.56))),
                (-1,Vector((.4,-.44,.95))),(0,Vector((side,.39,.935))),
                (2,Vector((side+(.21 if kind!="tip" else 0),.85,.56)))])
            if kind!='tip':
                # Spread pronation over the deceleration instead of flipping
                # the palm as the forearm passes across the chest.
                hints.extend([(4,Vector((.82,-.12,-.56))),(8,Vector((.78,.0,.62))),
                              (10,Vector((.94,.0,.35)))])
            else:hints.extend([(6,Vector((1,.56,.34))),(10,X)])
        hints.extend([(14,X),(27,X),(39,X)])
        angles=[]
        for f,x in hints:
            m=span[f+IMPACT]
            pole=m.col[1]
            lead=(x-pole*x.dot(pole)).normalized()
            if angles:
                start=angles[-1][1]
                old=Quaternion(pole,start) @ m.col[0]
            else:start,old=0.,m.col[0]
            from math import atan2
            a=atan2(pole.dot(old.cross(lead)),old.dot(lead))
            angles.append((f,start+a))
        for n,(bones,curl) in enumerate(frames):
            roll,=curve(n-IMPACT,angles)
            bones[k]=transform(bones[k].translation,span[n] @ Matrix.Rotation(roll,3,'Y'))

def build():
    src=json.loads(gzip.decompress((RIG/'athlete-3.json.gz').read_bytes()))
    rest=[matrix(m) for m in src['frames'][0]['m']]
    rig=bpy.data.objects['农林 09 • Rig']
    body=bpy.data.objects['农林 09 • 运动装备']
    bind=[rig.data.bones[k].matrix_local.copy() for k in BONES]
    offsets=[m.inverted() @ b for m,b in zip(rest,bind)]
    previous={}
    def write(frame,poses,curl):
        for i,key in enumerate(BONES):
            pb=rig.pose.bones[key]
            parent=PARENTS[i]
            info={} if parent<0 else dict(parent_matrix=poses[parent],parent_matrix_local=bind[parent])
            local=pb.bone.convert_local_to_pose(poses[i],bind[i],invert=True,**info)
            loc,q,sc=local.decompose()
            if key in previous and previous[key].dot(q)<0:q.negate()
            previous[key]=q.copy()
            pb.location=loc
            pb.rotation_quaternion=q
            pb.scale=sc
            for prop in ('location','rotation_quaternion','scale'):
                pb.keyframe_insert(data_path=prop,frame=frame,group=key)
        for s in range(1,5):
            block=body.data.shape_keys.key_blocks['Grip %d'%s]
            block.value=max(0,1-abs(curl*4-s))
            block.keyframe_insert(data_path='value',frame=frame)
    scene=bpy.context.scene
    rig['attack_takes']=','.join(TAKES)
    rig['moves']=' / '.join(TAKES)
    rig.animation_data.action.name='农林 09 • 五种扣球'
    scene.frame_end=START+SAMPLES*len(TAKES)-1
    for m in list(scene.timeline_markers):
        if m.name.startswith('09 / '):scene.timeline_markers.remove(m)
    for index,kind in enumerate(TAKES):
        begin=START+index*SAMPLES
        frames=[pose(i-IMPACT,kind) for i in range(SAMPLES)]
        axial_roll(frames,kind)
        for i,(bones,curl) in enumerate(frames):
            lift=jump_height(i-IMPACT)
            for m in bones:m.translation.y+=lift
            write(begin+i,[C @ m @ off for m,off in zip(bones,offsets)],curl)
        scene.timeline_markers.new('09 / '+TITLES[index],frame=begin+IMPACT)
    scene.frame_set(1)
    bpy.context.view_layer.update()

def jump_height(frame):
    return max(0.,.763*(1.-(frame/12.)**2))

if __name__=='__main__':
    build()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath,compress=True)

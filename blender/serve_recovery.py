"""Arm paths for the jump serve and thigh roll for the floor recovery.

Use the same 30 Hz clock, in court coordinates (Y up). The approach and
flight, toss, contact frame and first two pre-contact samples are retained.
"""
from mathutils import Matrix, Vector
from math import atan2


def transport(path, joint, start, end):
    """Carry a cross-axis along a chain, paying off roll between key poses."""
    first = path[start][joint].to_quaternion().to_matrix()
    final = path[end][joint].to_quaternion().to_matrix()
    frames = [first]
    for tick in range(start + 1, end + 1):
        axis = path[tick][joint].col[1].xyz.normalized()
        prev = frames[-1]
        frames.append(prev.col[1].rotation_difference(axis).to_matrix() @ prev)
    a, b = frames[-1].col[0], final.col[0]
    roll = atan2(final.col[1].dot(a.cross(b)), a.dot(b))
    for tick in range(start + 1, end):
        w = (tick - start) / (end - start)
        angle = roll*w*w*(3 - 2*w)
        old = path[tick][joint]
        basis = frames[tick-start] @ Matrix.Rotation(angle, 3, 'Y')
        path[tick][joint] = Matrix.LocRotScale(old.translation, basis, old.to_scale())


# Upper arm, forearm. Lead with the elbows before the hands, close the
# non-striking arm to the ribs, then let the right shoulder travel through.
TOSS = [
    (-14, -.52,-.62,-.56, .23,.58,-.81),
    (-12, -.44,-.46,-.77, .17,.61,-.77),
    (-10, -.41,-.17,-.89, .12,.73,-.68),
    ( -8, -.38,.22,-.89,  .12,.82,-.58),
    ( -6, -.31,.59,-.74,  .14,.86,-.52),
    ( -5, -.22,.78,-.52,  .19,.86,-.51),
    ( -4, -.28,.71,-.62,  .39,.83,-.45),
    ( -3, -.42,.09,-.88,  .58,.59,-.58),
    ( -2, -.59,-.49,-.61, .67,.12,-.72),
]
WIND = [
    (-15, .44,-.64,.62,  -.09,-.97,.19),
    (-13, .53,-.38,.72,  -.24,-.81,.51),
    (-11, .44,-.50,.74,  -.3,-.79,.53),
    ( -9, .63,-.32,.76,  -.28,-.90,.26),
    ( -8, .86,-.08,.51,  .12,-.72,-.67),
    ( -7, .99,.15,.22,   .29,.045,-.96),
    ( -6, .86,.32,.39,   .23,.76,-.6),
    ( -5, .71,.38,.58,   .17,.98,-.03),
    ( -4, .65,.51,.56,   .1,.86,.51),
    ( -3, .61,.74,.27,   .16,.94,.33),
]
FOLLOW = [
    ( 1, .31,.87,-.37,    .03,.77,-.64),
    ( 2, .36,.61,-.72,   -.24,.21,-.95),
    ( 3, .31,.16,-.95,   -.61,-.32,-.72),
    ( 4, .15,-.27,-.95,  -.83,-.39,-.38),
    ( 5, .01,-.62,-.78,  -.92,-.34,-.14),
    ( 7,-.18,-.89,-.41,  -.92,.01,-.35),
    ( 9,-.08,-.98,-.19,  -.78,.16,-.57),
    (11, .14,-.97,-.18,  -.51,-.06,-.86),
]


def arc(path, j, begin, keys, end):
    from attack_actions import aim, curve, transform, rot
    def key(f):
        return (f, *(-path[f][j].col[1].xyz), *(-path[f][j+1].col[1].xyz))
    sequence = [key(begin), *keys, key(end)]
    for f in range(begin+1, end):
        values = curve(f,sequence)
        u = Vector(values[:3]).normalized()
        v = Vector(values[3:]).normalized()
        shoulder = path[f][j].translation
        elbow = shoulder + .313*u
        wrist = elbow + .287*v
        # A small amount of wrist lag on the upswing, flexion over the
        # ball after contact and gradual relaxation on the way down.
        angle, = curve(f,[(-13,0),(-9,-7),(-6,5),(-4,10),(-2,3),
                          (0,-4),(2,-28),(5,-16),(9,-3),(14,0)])
        finger = rot(angle if j==6 else .36*angle,0,0) @ v
        if f<begin+4:
            # Ease out of the extended fingers of the toss before folding
            # into the backswing. A bent wrist must not reverse in one frame.
            initial = -path[begin][j+2].col[1].xyz.normalized()
            finger = initial.slerp(finger, (f-begin)/4.)
        path[f][j:j+3] = [transform(shoulder,aim(u)),transform(elbow,aim(v)),
                          transform(wrist,aim(finger))]
    for bone in range(j,j+3):
        transport(path,bone,begin,end)


def polish(moves, raw):
    from studio import C
    for section, clip in enumerate(moves):
        if clip not in ('serve','dive'):
            continue
        at = 1+66*section+26
        path = {f:[C @ matrix for matrix in raw[at+f]] for f in range(-17,18)}
        if clip == 'serve':
            arc(path,3,-16,TOSS,-1)
            arc(path,6,-17,WIND,-2)
            arc(path,6,0,FOLLOW,14)
        else:
            # The leg crosses the reference X axis as the athlete rolls.
            # Preserve every joint position while avoiding the axial flip.
            transport(path,12,3,17)
        for f, frame in path.items():
            raw[at+f] = [C @ matrix for matrix in frame]

extends RefCounted
## Five-one system. Local x is right when looking at the net, depth is
## measured FROM the net. Every row lists zones 1..6, not player indices.
## The order of the team sheet is OH, S, MB, OH, OP, MB. On receive one
## outside drops from the front row and the other outside and L complete
## the line. The three hidden players release only AFTER service contact.
const RECEIVE=[
    # S in 2. Hide the opposite behind L, still to its left in zone 5.
    [Vector2(3.18,6.54),Vector2(1.29,1.07),Vector2(-.53,1.48),Vector2(-3.06,5.03),Vector2(-.66,7.8),Vector2(.23,6.03)],
    # S in 1. L in 5 receives left. Shift the passing outside to the
    # seam, so the opposite need not start near the left antenna.
    [Vector2(3.78,2.32),Vector2(.75,1.01),Vector2(-.28,5.18),Vector2(-1.10,2.71),Vector2(-3.04,6.17),Vector2(2.94,5.92)],
    # S in 6, stacked behind the opposite. L covers the right in 1.
    [Vector2(3.05,6.35),Vector2(-.12,5.14),Vector2(-.76,2.17),Vector2(-1.97,1.05),Vector2(-3.01,5.89),Vector2(1.22,2.86)],
    # S in 5. Remain behind 4 and left of L until the serve is hit.
    [Vector2(3.09,5.83),Vector2(2.93,1.55),Vector2(.21,1.22),Vector2(-3.12,4.78),Vector2(-.71,5.13),Vector2(.33,6.52)],
    # S in 4, L in 6. Tuck the opposite up on the right.
    [Vector2(3.82,2.70),Vector2(.92,1.68),Vector2(-.28,5.08),Vector2(-.93,.79),Vector2(-3.13,5.94),Vector2(2.98,6.30)],
    # S in 3. The outside in 2 can pass middle and still run to 4.
    [Vector2(3.02,6.37),Vector2(-.25,5.05),Vector2(-.91,1.03),Vector2(-2.14,1.39),Vector2(-3.04,5.76),Vector2(1.31,2.48)],
]
const FRONT=[4,3,2]
const BACK=[5,6,1]
const MIDDLES=[2,5]
const OUTSIDES=[0,3]

static func zone_of(uid:int,rotation:int)->int:
    return posmod(uid%6-rotation,6)+1

static func back_middle(rotation:int)->int:
    return 2 if zone_of(2,rotation) in BACK else 5

static func relieved(slot:int,zone:int,serving:bool)->bool:
    return slot%6 in MIDDLES and (zone in [5,6] or (zone==1 and not serving))

static func next_member(g,uid:int)->int:
    var team:=int(uid>=6)
    var zone:=zone_of(uid,g.rotations[team])
    if (team==1 or not g.libero_rest) and relieved(uid,zone,g.serving_side==team):
        return 12+team
    return g.roster.starters[uid]

static func changes(g,team:int)->Array:
    # Keep the shot and replay on the old uniforms until the whistle ends.
    if g.mode!="match" or g.phase!="dead" or (maxi(g.score[0],g.score[1])>=g.goal and absi(g.score[0]-g.score[1])>=2):
        return []
    var diff:=[]
    for slot in 6:
        var uid:=slot+team*6
        var before:int=g.athletes[uid].member_id
        var after:=next_member(g,uid)
        if before!=after:
            diff.append({"from":before,"to":after,"zone":zone_of(uid,g.rotations[team]),"team":team})
    return diff

static func passes(p)->bool:
    # If the libero is deliberately rested, the back middle takes that lane.
    return p.uid%6 in OUTSIDES or (p.uid%6 in MIDDLES and p.zone in BACK)

func spot(zone:int,rotation:int,receiving:bool)->Vector3:
    if receiving:
        var at:Vector2=RECEIVE[posmod(rotation,6)][zone-1]
        return Vector3(at.x,0,at.y)
    if zone==1:return Vector3(1.38,0,9.39)
    # On our serve the non-servers can start in their blocking / base
    # defence positions. Keep the two defenders apart while 1 serves.
    var slot:=posmod(zone-1+rotation,6)
    if zone in FRONT:
        if slot in OUTSIDES:return Vector3(-2.86,0,1.14)
        if slot in MIDDLES:return Vector3(.0,0,.86)
        return Vector3(2.87,0,1.14)
    return Vector3(-2.83,0,5.45) if zone==5 else Vector3(.0,0,6.35)

func pass_cost(p,distance:float,_time:float)->float:
    if passes(p):return -.046
    # Preserve emergency pickups on a short floater. A seam ball going
    # through a stacked player is still a real touch, never a ghost pass.
    return .36*smoothstep(.36,1.71,distance)+(.085 if p.uid%6==1 else .0)

static func route(slot:int,zone:int)->Vector3:
    # Shared with the six-rotation board. The other two passers stay in
    # reception. The actual player taking the serve always has priority.
    if slot==1:return Vector3(1.06,0,1.68)
    if zone in FRONT:
        if slot in OUTSIDES:return Vector3(-3.64,0,3.57)
        if slot in MIDDLES:return Vector3(-.46,0,2.73)
        return Vector3(3.55,0,3.62)
    if slot==4:return Vector3(2.98,0,5.32)
    return Vector3.INF

func release(g)->void:
    # Only off-ball assignments change here. Do not take the receiver's
    # feet or the user's controls away, and never teleport an actor.
    for p in g.athletes:
        if p.uid==g.cpu.receiver or not g.cpu.support.has(p.uid):continue
        var slot:int=p.uid%6
        var local:Vector3
        if p.team!=g.serving_side:
            local=route(slot,p.zone)
            # The coach has already populated generic defensive bases.
            # Keep the two off-ball back passers in their lanes until
            # first contact instead of dragging them through the passer.
            if local==Vector3.INF:local=Vector3(p.position.x*p.side,0.,p.position.z*p.side)
        elif p.zone in FRONT:
            local=spot(p.zone,g.rotations[p.team],false)
        elif slot in MIDDLES:local=Vector3(-2.84,0,5.3)
        elif slot in OUTSIDES:local=Vector3(.0,0,6.58)
        else:local=Vector3(2.86,0,5.38)
        if local.distance_to(g.cpu.stance*p.side)<1.08:
            local.x=clampf(local.x+(-1.14 if local.x>0 else 1.14),-4.03,4.03)
        g.cpu.support[p.uid]=local*p.side

func give_space(g,p)->void:
    # Yield to the runner playing the ball. A release to the pin or to
    # back-right sometimes cuts through a receiver chasing a short serve.
    # Steer with the ordinary motor, using their current velocity only.
    var receiver:int=g.cpu.receiver
    if receiver<0 or receiver==p.uid:return
    var passer=g.athletes[receiver]
    var gap:Vector3=p.position-passer.position
    gap.y=.0
    if gap.length_squared()>7.84:return
    var wish:Vector3=p.move_dir.limit_length(1.)*p.speed_limit
    var relative:Vector3=wish-passer.velocity
    relative.y=.0
    var look:=clampf(-gap.dot(relative)/maxf(.1,relative.length_squared()),0.,.25)
    var near:=gap+relative*look
    if near.length_squared()>=.99:return
    var away:=gap.normalized()
    var safe_speed:=clampf((.87-gap.length())*6.65,-4.3,4.3)
    var correction:=safe_speed-relative.dot(away)
    if correction>.0:
        p.move_dir=(wish+away*correction).limit_length(p.speed_limit)/maxf(.01,p.speed_limit)

func limit_step(g,p)->void:
    # With the opponents serving, keep the feet on the correct side of
    # adjacent teammates until impact. All limits disappear on contact.
    var row:Array=FRONT if p.zone in FRONT else BACK
    var i:=row.find(p.zone)
    var x:float=p.position.x*p.side
    var z:float=p.position.z*p.side
    var left:float=-4.29 if i==0 else g.zone_player(p.team,row[i-1]).position.x*p.side+.22
    var right:float=4.29 if i==2 else g.zone_player(p.team,row[i+1]).position.x*p.side-.22
    var next_x:=clampf(x,left,right)
    var next_z:float
    if p.zone in FRONT:
        next_z=clampf(z,.28,g.zone_player(p.team,BACK[i]).position.z*p.side-.22)
    else:
        next_z=clampf(z,g.zone_player(p.team,FRONT[i]).position.z*p.side+.22,8.80)
    if not is_equal_approx(next_x,x):
        p.position.x=next_x*p.side
        p.velocity.x=.0
    if not is_equal_approx(next_z,z):
        p.position.z=next_z*p.side
        p.velocity.z=.0

extends RefCounted
## The away bench sees the flight *after* each home swing. Carry a read
## between rallies, never between matches. Coordinates face the away court.
const Air=preload("res://air.gd")
const LABELS={"left":"封左路","center":"挤中路","right":"封右路","short":"防短球"}
const HINTS={"left":"试打右路","center":"试打两翼","right":"试打左路","short":"试压底线"}
var press:=""
var streak:=0
var reads:=0
var switches:=0
var _last:=""
var _anchor:=Vector3.ZERO
var _flight:=-1

func reset()->void:
    press=""
    streak=0
    reads=0
    switches=0
    _last=""
    _anchor=Vector3.ZERO
    _flight=-1

func label()->String:
    return LABELS.get(press,"")

func hint()->String:
    return HINTS.get(press,"")

func enabled(g)->bool:
    return g.mode=="match" and not g.networked and not g.learning and not g.running_lesson

func note(g,drop:Dictionary)->void:
    if not enabled(g) or g.last_team!=0 or g.last_kind not in ["spike","tip"]:return
    if _flight==g.ball.flight_id:return
    _flight=g.ball.flight_id
    var at:Vector3=drop.p
    # Use the familiar, unblocked landing estimate. No part of this read
    # changes the receiver assigned to a ball that is already in flight.
    if not drop.cross or drop.clearance<0. or absf(drop.net.x)>4.5 or at.z>=0. or not Air.in_bounds(at):
        _last=""
        press=""
        streak=0
        return
    var lane:="center"
    if at.z> -3. or (g.last_kind=="tip" and at.z> -4.):lane="short"
    elif at.x< -1.45:lane="left"
    elif at.x>1.45:lane="right"
    if lane==_last:
        streak+=1
        _anchor=_anchor.lerp(at,.55)
    else:
        if press!="":switches+=1
        streak=1
        _last=lane
        _anchor=at
    press=lane if streak>=2 else ""
    if streak==2:reads+=1

func commitment(level:float,tactic:int)->float:
    if press=="":return .0
    # More aggressive teams start moving earlier and vacate more space.
    var specialty:bool=(press=="short" and tactic==3) or (press in ["left","right"] and tactic in [1,2]) or (press=="center" and tactic==4)
    return clampf(.62+.128*level+.068*mini(2,streak-2)+(.085 if specialty else .0),.55,1.)

func shift_block(at:Vector3,weight:float)->float:
    if weight<=.0:return .0
    # The old target defines a ray from the visible new set to the floor.
    # Shift both hands together so the *other* side of the block opens up.
    var depth:=absf(at.z)
    var tape_x:=lerpf(at.x,_anchor.x,depth/(depth+absf(_anchor.z)))
    var neutral:=at.x*(1.-.067*depth)
    return clampf(tape_x-neutral,-.52,.52)*weight

func cover(base:Vector3,zone:int,weight:float,peeled:bool)->Vector3:
    # Only off-ball players can shift. These are motor destinations; the
    # athletes still need to brake, turn and actually get there in time.
    if weight<=.0:return base
    var target:=base
    if zone in [2,3,4]:
        if not peeled:return base
        target=Vector3(clampf(_anchor.x,-3.85,3.85),0,clampf(_anchor.z-.47,-3.79,-1.51))
        return base.lerp(target,weight)
    var wing:float=0. if zone==6 else (-1. if zone==1 else 1.)
    var depth:=clampf(_anchor.z-.57,-8.19,-3.61)
    match press:
        "left","right":
            var side:float=-1. if press=="left" else 1.
            if wing==side:
                target.x=side*clampf(absf(_anchor.x),2.24,3.91)
                target.z=depth
            elif wing==.0:
                target.x=side*1.13
                target.z=lerpf(-6.3,depth,.47)
            else:
                target.x=wing*1.14
                target.z=-5.9
        "center":
            if wing==.0:
                target.x=clampf(_anchor.x,-.84,.84)
                target.z=depth
            else:
                target.x=wing*1.98
                target.z=lerpf(-6.21,depth,.29)
        "short":
            target.x=wing*2.68+clampf(_anchor.x*.19,-.65,.65)
            target.z=-4.48 if wing==.0 else -5.26
    return base.lerp(target,weight)

func preference(tactic:int,draw:float)->float:
    # One roll at the start of the swing. A school has a favorite route
    # but pressure at the net and an unguarded lane can outweigh the bias.
    if tactic not in [1,2,4]:return draw
    if draw>=.68:return (draw-.68)/.32
    return .43 if tactic==1 else (.18 if tactic==2 else .65)

func shot_bonus(style:float,wing:float,at:Vector3,tight:bool,space:float)->float:
    # The old flat bonus on every steep attack stacked with the ordinary
    # lane bonus, making the three-metre strip win almost every comparison.
    if style<.27:return .68 if wing*at.x>2.55 and absf(at.z)>4. else .0
    if style<.57:return .68 if wing*at.x< -2.45 else .0
    if style<.77:return .72 if absf(at.z)>6.76 else .0
    return .47 if tight and space>.88 else .0

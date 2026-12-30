extends RefCounted
## Opposite front row on a human hitter's set. Commit once at release.
## Positions below are motor targets, never contact points or ball impulses.
const Air=preload("res://air.gd")
var _history:={}
var _last_play:=-1
var _flight:=-1
var _line:=.0
var _cross:=.0
var _pin:=false
var _peel:=-1
var _cover:=Vector3.ZERO

func reset()->void:
    _history.clear()
    _last_play=-1
    clear()

func clear()->void:
    _flight=-1
    _peel=-1

func _eligible(g)->bool:
    return not (g.networked or g.autopilot or g.learning or g.running_lesson) and (g.mode=="match" or (g.mode=="spike" and g.training_defense))

func observe(g,drop:Dictionary)->void:
    if not _eligible(g) or g.last_team!=0 or g.last_touch!=g.active or g.last_kind not in ["spike","tip"]:return
    if _last_play==g.ball.flight_id or not drop.cross or drop.clearance<.0 or absf(drop.net.x)>4.5:return
    _last_play=g.ball.flight_id
    # A pin change mirrors line / angle tendencies. Store the last three
    # actual outbound trajectories per hitter, not keys, guesses or serves.
    var key:int=g.athletes[g.last_touch].member_id
    var shots:Array=_history.get(key,[])
    var pin:float=signf(g.ball.position.x)
    var direction:=.0
    if absf(g.ball.position.x)>1.43:
        direction=clampf((drop.p.x*pin-.55)/2.35,-1.,1.)
    var short:bool=drop.p.z> -3.15 or (g.last_kind=="tip" and drop.p.z> -4.)
    shots.push_front(Vector2(direction,float(short)))
    if shots.size()>3:shots.pop_back()
    _history[key]=shots

func _travel_margin(g,p,dest:Vector3,level:float)->float:
    # Ground time left after recognition, acceleration and the jump.
    # A lateral stride already in the right direction buys an extra step.
    var path:=Air.horizontal(dest-p.position)
    var speed:float=(6.47+.26*level)*p.speed_factor()
    var available:float=g.cpu.wall_at-g.cpu.think_after-g.cpu.block_lead(p)
    var initial:float=Air.horizontal(p.velocity).dot(path.normalized())
    var accel:=maxf(.0,speed-initial)/33.
    var travel:=speed*(available+.07)-.5*accel*(speed-initial)
    if p.airborne or p.prep>=.0 or p.action=="dive":return -10.
    return maxf(.0,travel)-path.length()

func plan(g,distances:Array,level:float)->void:
    var c=g.cpu
    if distances.is_empty() or c.receiver!=g.active or not _eligible(g) or not g.human.human or g.human.team!=0:return
    var at:Vector3=c.predicted
    _flight=g.ball.flight_id
    var lead=g.athletes[distances[0][1]]
    var wing:=signf(at.x) if absf(at.x)>.1 else 1.
    _pin=absf(at.x)>1.43
    # Intersections of a deep drive and its angle with the plane of the net.
    var depth:=maxf(.25,absf(at.z))
    _line=lerpf(at.x,wing*3.49,(depth+.1)/(depth+6.64))
    _cross=lerpf(at.x,-wing*3.17,(depth+.1)/(depth+5.76))
    var tendency:=Vector2.ZERO
    var shots:Array=_history.get(g.human.member_id,[])
    for i in shots.size():tendency+=shots[i]*float([.60,.28,.12][i])
    var read:float=c.rival.commitment(level,c.tactic)
    var bias:=clampf((lead.position.x-at.x)*wing+.33,-.56,.56)
    bias+=.21 if c.tactic==2 else -.21 if c.tactic==1 else .0
    bias+=tendency.x*(1.15+.23*level)
    bias+=c.rival.shift_block(at,read)*wing
    # On a poor first pass the hitter is off the net. Avoid overcommitting
    # to an extreme angle there, leaving a clear hole through the centre.
    var aim:=clampf(.5+bias*.71,.0,1.)
    var centre:=lerpf(_cross,_line,aim)
    var neutral:=at.x*(1.-.067*depth)
    if not _pin:centre=neutral+c.rival.shift_block(at,read)
    elif depth>1.4:centre=lerpf(centre,neutral,.41*smoothstep(1.4,3.7,depth))
    var single:=Vector3(clampf(centre,-4.25,4.25),.0,-.318)
    c.wall=[lead.uid]
    c.assignments.clear()
    c.assignments[lead.uid]=single
    if distances.size()<2:return
    var partner=g.athletes[distances[1][1]]
    # Keep the same order as the two defenders' feet. No swapping sides.
    var side:=1. if lead.position.x>partner.position.x else -1.
    centre=clampf(centre,-3.86,3.86)
    # On a back-row attack the two wings are farther apart at the tape.
    # A pair still split between their own pins may each take an angle,
    # leaving a channel down the middle. A repeated read closes it again.
    var apart:=smoothstep(2.21,3.1,absf(lead.position.x-partner.position.x))
    var spread:=.392+.28*apart*smoothstep(2.03,3.12,depth)*(1.-read)
    var first:=Vector3(clampf(centre+side*spread,-4.27,4.27),.0,-.318)
    var second:=Vector3(clampf(centre-side*spread,-4.27,4.27),.0,-.338)
    var margin:=_travel_margin(g,partner,second,level)
    var protect:bool=c.rival.press=="short" or tendency.y>.62
    if protect or margin<-.68 or _travel_margin(g,lead,first,level)<-.50:
        _peel=partner.uid
        _cover=Vector3(clampf(at.x*.68-wing*.58,-3.44,3.44),0,-2.31-.58*tendency.y)
        if c.rival.press=="short":_cover=c.rival.cover(_cover,partner.zone,read,true)
        # An outside set ahead of the blocker can outrun the line block.
        # Take the angle from the existing plant instead of chasing the
        # antenna through takeoff. A deliberate line shot can then beat it.
        var line_gap:float=(_line-lead.position.x)*wing
        if _pin and line_gap>.68 and c.wall_at-c.think_after<.67 and read<.5:
            single.x=lerpf(lead.position.x,_cross,.37)
            c.assignments[lead.uid]=single
        return
    # A late middle takes the part of the angle they can reach. The pin
    # blocker keeps their line and a real seam can remain between hands.
    var gap:=clampf(-margin+.045,.0,1.43-2.*spread)
    second.x=clampf(second.x-side*gap,-4.27,4.27)
    c.wall.append(partner.uid)
    c.assignments[lead.uid]=first
    c.assignments[partner.uid]=second

func cover(uid:int,base:Vector3)->Vector3:
    return _cover if _flight>=0 and _peel==uid else base

func label(g)->String:
    var c=g.cpu
    if _flight<0 or _flight!=g.ball.flight_id or c.receiver!=g.active or c.duty!="spike":return ""
    if not _eligible(g) or g.paused_play or g.replaying or g.phase!="live" or g.clock<c.think_after:return ""
    var feet:=[]
    for uid in c.wall:
        var p=g.athletes[uid]
        if p.position.z< -1.02 or absf(p.position.x-c.assignments[uid].x)>.54:continue
        if p.airborne and not p.blocking:continue
        feet.append(p.position.x)
    if feet.is_empty():return ""
    if feet.size()!=c.wall.size() and c.wall_at-g.clock>.33:return ""
    if feet.size()==2:
        if absf(feet[0]-feet[1])>1.12:return "拦网有缝"
        if not _pin:return "双人并拦"
        var centre:float=(feet[0]+feet[1])*.5
        if absf(absf(centre-_line)-absf(centre-_cross))<.22:return "双人并拦"
        return "封直线" if absf(centre-_line)<absf(centre-_cross) else "封斜线"
    return "单人拦网"

extends RefCounted
## Routes are expressed in metres, in the attacking team's court coordinates.
## The setter and the runners can read the same call before the second touch.
## The runner must reach the called floor position. Only height and timing
## account for the hitter's jump, never their current position.
const Air=preload("res://air.gd")
const OUTSIDE=4
const QUICK=3
const RIGHT=2
const PIPE=6
const BACK_RIGHT=1
const LABELS={4:"四号位高球",3:"三号位快球",2:"二号位背传",6:"六号位后攻",1:"一号位后攻"}
## The opening ball is a high set to the left pin. The remaining seven
## are drawn without replacement from a balanced group. A fast feed has
## its own anticipation distance so a long change of side stays playable.
const PRACTICE=[
    [RIGHT,1.02,.0,.0,"二号位背传"],
    [PIPE,1.11,.0,.0,"中路后攻"],
    [QUICK,.765,.0,.0,"近体快"],
    [OUTSIDE,.84,.24,.0,"平拉开"],
    [BACK_RIGHT,1.17,.0,.0,"右翼后攻"],
    [QUICK,.855,-1.23,.08,"短平快"],
    [OUTSIDE,1.35,.84,.83,"开网高球"]
]
var basket:=[]
var drill_time:=1.19
var drill_label:=""
var feet:={}
var lanes:={}
var drill_foot:=Vector3.INF
var drill_lane:=OUTSIDE

func reset()->void:
    feet.clear()
    lanes.clear()
    drill_foot=Vector3.INF

func lane(p)->int:
    var role:int=p.shirt_id%6
    if p.zone in [1,5,6]:
        return BACK_RIGHT if role in [1,4] else PIPE
    if role in [0,3]:return OUTSIDE
    if role in [2,5]:return QUICK
    return RIGHT

func _base(code:int,release:Vector3)->Vector3:
    # A first pass well off the net leads to a higher and deeper set.
    # A good pass gives the front row a tight, hittable set. An off-net
    # setter has to leave more space, even when the attacker asks for power.
    var depth:=clampf((release.z-1.53)*.334,.0,.85)
    var lateral:=clampf(release.x*.074,-.2,.2)
    match code:
        OUTSIDE:return Vector3(-3.53+lateral,0,.907+depth)
        RIGHT:return Vector3(3.06+lateral,0,.946+depth)
        QUICK:return Vector3(clampf(release.x-.87,-1.12,1.02),0,.858+depth*.70)
        PIPE:return Vector3(-.36+lateral,0,3.96+depth*.7)
        BACK_RIGHT:return Vector3(2.67+lateral,0,4.03+depth*.74)
    return Vector3.ZERO

func plan(g,team:int,setter:int,release:Vector3)->void:
    reset()
    for id in range(team*6,team*6+6):
        var p=g.athletes[id]
        if id==setter or p.shirt_id in [12,13]:continue
        var code:=lane(p)
        var at:=_base(code,release*p.side)
        # Read the other front row. Widen a pin or move a quick away from
        # a committed block, then keep the call stable until release.
        var shift:=.0
        for other in range((1-team)*6,(1-team)*6+6):
            var rival=g.athletes[other]
            if rival.zone not in [2,3,4]:continue
            var dx:float=at.x-rival.position.x*p.side
            shift+=signf(dx)*(1.-smoothstep(.06,1.44,absf(dx)))*.19
        at.x=clampf(at.x+shift+g.rng.randf_range(-.19,.19),-4.01,3.83)
        at.z=maxf(.824,at.z+g.rng.randf_range(-.083,.13))
        feet[id]=at*p.side
        lanes[id]=code

func drill(g)->void:
    reset()
    drill_time=1.19
    drill_label=""
    if g.learning:
        # The stopped swing lesson has a fixed toss. The next lesson starts
        # away from the pin so it requires an actual approach.
        drill_lane=OUTSIDE
        drill_foot=Vector3(-2.38,0,1.43) if not g.running_lesson else Vector3(-3.53,0,1.42)
        return
    var index:int=g.attempts%8
    var offset:=Vector3.ZERO
    drill_lane=OUTSIDE
    if index==0:basket.clear()
    else:
        if basket.is_empty():
            var pool:=range(PRACTICE.size())
            var prev:=OUTSIDE
            while not pool.is_empty():
                var options:=[]
                for number in pool:
                    if PRACTICE[number][0]!=prev:options.append(number)
                if options.is_empty():options=pool
                var pick:int=options[g.rng.randi_range(0,options.size()-1)]
                basket.append(pick)
                prev=PRACTICE[pick][0]
                pool.erase(pick)
        var call:Array=PRACTICE[basket[index-1]]
        drill_lane=call[0]
        offset=Vector3(call[2],0,call[3])
        drill_time=call[1]
        drill_label=call[4]
    drill_foot=_base(drill_lane,Vector3(1.05,0,1.85))
    drill_foot+=offset
    if drill_lane==PIPE and index>0:drill_foot.x+=g.rng.randf_range(-1.38,1.38)
    if g.feed_style==2:
        drill_time=.861
        drill_label={RIGHT:"快速背传",OUTSIDE:"平拉开",QUICK:"三号位快球",PIPE:"中路后攻",BACK_RIGHT:"右翼后攻"}[drill_lane]
    elif g.feed_style==1:
        drill_time=1.23
        drill_label={RIGHT:"二号位高球",OUTSIDE:"四号位高球",QUICK:"中路高球",PIPE:"中路后攻",BACK_RIGHT:"右翼后攻"}[drill_lane]
    drill_foot.x+=g.rng.randf_range(-.26,.26)
    drill_foot.z=maxf(.824,drill_foot.z+g.rng.randf_range(-.125,.166))

func spot(p,practice:bool)->Vector3:
    if practice and drill_foot.is_finite():return drill_foot
    if feet.has(p.uid):return feet[p.uid]
    return _base(lane(p),Vector3(.9,0,1.56))*p.side

func contact(p,practice:bool)->Vector3:
    var line:=spot(p,practice)
    var rise:=.138*(1.-smoothstep(1.21,1.406,absf(line.z)))
    var high:float=2.884+rise
    return line+Vector3(.25*p.side,p.contact_height(high),-.41*p.side)

func name_for(p,practice:bool)->String:
    if practice and drill_label!="":return drill_label
    return LABELS[drill_lane if practice else lanes.get(p.uid,lane(p))]

func duration(code:int,distance:float,quality:float)->float:
    var base:float={OUTSIDE:1.19,RIGHT:1.035,QUICK:.831,PIPE:1.09,BACK_RIGHT:1.11}[code]
    return maxf(base+.054*maxf(0.,distance-3.)+.092*(1.-quality),.63+distance/10.8)

extends RefCounted
## Optional hold-and-release on top of a normal one-tap approach. The
## commitment is made before the arm moves. No writes to the ball,
## approach target, collision geometry or score.
const Air=preload("res://air.gd")
const START:=.405
const FLAT:=.288
const TOP:=.194
const LAST:=.118
const LABELS=["抢点平打","高点压腕","收力轻打"]
const SHOTS=["drive","power","roll"]
var held:=false
var chosen:=-1
var actor:=-1
var flight:=-1
var origin:=-1
var source:=""
var start:=-1.
var committed:=false

func clear()->void:
    held=false
    chosen=-1
    actor=-1
    flight=-1
    origin=-1
    source=""
    start=-1.
    committed=false

func eligible(g)->bool:
    if g.mode not in ["match","spike"] or g.learning or g.networked or g.autopilot or g.paused_play or g.replaying:return false
    if g.phase not in ["ready","live"] or g.serving():return false
    # A teammate can dig a rebound before the previous blocker lands.
    # Only queue the NEXT set. This cannot turn a block into an attack.
    return not g.human.blocking or (g.mode=="match" and g.approach_pending())

func release_key()->String:
    if source=="pad":return "A"
    if source==str(KEY_J):return "J"
    return "左键"

func incoming(g)->bool:
    return g.phase=="live" and g.cpu.duty=="spike" and g.cpu.receiver==g.active and g.cpu.arrival>=g.clock-.075 and g.last_touch!=g.active

func press(g,code:String,device:String)->void:
    if code in ["power","cut","alt"] and not committed:
        clear()
        return
    if code!="main" or not eligible(g) or not (g.approach_pending() or incoming(g)):return
    if not g.approach_pending() and (g.human.action in ["spike","tip"] or (g.human.airborne and g.human.swung_this_jump)):return
    if held and actor==g.active:return
    clear()
    held=true
    source=device
    start=g.clock
    actor=g.active
    origin=g.ball.flight_id
    if incoming(g):flight=origin

func valid(g)->bool:
    return actor==g.active and eligible(g) and incoming(g) and flight==g.ball.flight_id

func stage(eta:float)->int:
    if eta>FLAT:return 0
    return 1 if eta>TOP else 2

func cursor(g)->float:
    # A tired player spends less time in the air. Scale the visible
    # decision strip with that jump, keeping the physical release limit.
    var remaining:float=g.cpu.arrival-g.clock
    var span:float=clampf(remaining+g.human.jump_clock,.323,.45)
    return LAST+(remaining-LAST)*(START-LAST)/(span-LAST)

func reading(g)->bool:
    return held and not committed and valid(g) and g.human.airborne and not g.human.swung_this_jump and not g.human.blocking and g.clock-start>=.072 and cursor(g)<=START+.018

func choice(g)->int:
    if not valid(g):return -1
    if chosen>=0:return chosen
    return stage(cursor(g)) if reading(g) else -1

func release(g,device:String)->void:
    if not held:return
    if g!=null and source!="" and device!=source:return
    if g!=null and reading(g):
        chosen=stage(cursor(g))
        held=false
    else:clear()

func track(g)->void:
    if actor<0:return
    if actor!=g.active or not eligible(g):
        clear()
        return
    if g.ball.flight_id==origin and flight<0 and g.approach_pending():return
    if incoming(g) and flight<0:flight=g.ball.flight_id
    if not valid(g):
        clear()
        return
    # Holding past the last window still gives a playable roll shot.
    # A steep falling set requires an earlier arm swing. Select the
    # safety shot before that command, never on the following tick.
    if held and reading(g) and g.cpu.arrival-g.clock<=maxf(LAST+.006,lead(g,"main")):
        chosen=2
        held=false

func lead(g,code:String)->float:
    if code=="alt":return .119
    if code!="main" or not valid(g):return .139
    # Limit the change on a very steep set. A high ball falls much
    # farther in one hundredth of a second than a first-tempo set.
    var fall:=clampf(5./maxf(4.,absf(g.ball.linear_velocity.y)+1.2),.53,1.)
    if chosen==0:return .139+.018*fall
    if chosen==1:return .138
    if held or chosen==2:return .139-.018*fall
    return .139

func style(g,code:String)->String:
    if code=="main" and valid(g) and chosen>=0:return SHOTS[chosen]
    return code

func timing(g)->String:
    if not valid(g) or chosen<0:return ""
    return LABELS[chosen]

func plant_lead(g)->float:
    var p=g.human
    var baseline:float=.474+p.hang_extra
    if not eligible(g) or not incoming(g):return baseline
    # Estimate the same leg impulse used by Athlete.jump(). The plant
    # is earlier for a high ball, later for a fatigued back-row runner.
    var run:float=Air.horizontal(p.velocity).length()
    var lift:float=clampf(g.cpu.predicted.y-p.contact_height(2.899),.0,.138)
    var base:float=clampf(.715+.018*run+p.base_lift,.62,.895)
    var energy:float=p.Growth.jump_height(p.jump_level,minf(.958,base+lift))-p.jump_loss()
    var apex:=sqrt(2.*maxf(.4,energy)/Air.GRAVITY)
    return clampf(apex+.078,baseline-.055,baseline+.043)

func entry(g)->Vector3:
    var dest:Vector3=g.approach_target()
    if not eligible(g) or g.mode!="match" or not dest.is_finite():return dest
    var b=g.tactics
    if not b.waiting(g) or b.hitter!=g.active:return dest
    # Approach from outside on the pins. A quick already needs a planted
    # hitter before the ball leaves the setter, so avoid a long detour.
    var free:float=maxf(.0,b.duration-g.human.hang_extra-.53)
    var length:=clampf(free*2.15,.0,1.45)
    var offset:=Vector3(clampf(.15*dest.x,-.46,.46),.0,1.).normalized()*length
    return dest+offset

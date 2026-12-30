extends RefCounted
## One pool per match, indexed by member, never by shirt number or court slot.
const Roster=preload("res://roster.gd")
const MAXIMUM:=100.
const RECOVERY:=1.8
const ACTION_COST={"spike":1.15,"tip":.48,"dive":1.45,"dig":.35,"set":.34,"serve":.50}
var _energy:=PackedFloat64Array()
var enabled:=false

func _init()->void:
    _energy.resize(Roster.PLAYERS.size())
    reset(false)

func reset(in_match:bool)->void:
    enabled=in_match
    _energy.fill(MAXIMUM)

func value(id:int)->float:
    return _energy[id]

func spend(id:int,amount:float)->void:
    if enabled and amount>0.:_energy[id]=maxf(.0,_energy[id]-amount)

func fatigue(id:int)->float:
    # A gradual loss of output, more noticeable late in a long match.
    var lost:=1.-value(id)/MAXIMUM
    return lost*(.55+.45*lost)

func swing(id:int,action:String,style:String)->void:
    spend(id,1.65 if action=="spike" and style=="power" else ACTION_COST.get(action,.0))

func tick(athletes:Array,phase:String,dt:float,phase_time:float)->void:
    if not enabled:return
    # Read the actual bodies. A queued change must not start recovery early.
    var playing:=0
    for p in athletes:
        if not p.visible:continue
        var id:int=p.member_id
        playing|=1<<id
        if phase=="dead":continue
        var cost:=.28 if phase in ["toss","live"] else .0
        if not p.airborne:
            var pace:=Vector2(p.velocity.x,p.velocity.z).length()
            cost+=pace*.09+maxf(.0,pace-6.5)*.21
        spend(id,cost*dt)
    # Do not let a held serve turn into unlimited recovery between points.
    if phase=="ready" and phase_time>1.22:return
    for id in _energy.size():
        if (playing & (1<<id))==0 and _energy[id]<MAXIMUM:
            _energy[id]=minf(MAXIMUM,_energy[id]+RECOVERY*dt)

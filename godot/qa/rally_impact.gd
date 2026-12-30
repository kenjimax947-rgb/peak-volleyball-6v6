extends "res://qa/quickplay.gd"
## A complete 6v6 game, with early blocks and single-tap attacks. Read
## actual Jolt landings separately from all changes to a rally score.
var seen_landing:=-1
var seen_attack:=-1
var block_requests:=0
var blocked:=0
var pins:=0
var kills:=0
var hit_front:=0
var floor_direct:=0
var speed:=.0
var last_aim:=-1
var watch_attack:=-1
var task_wall:=[]
var logged_net:=-1
var examine:="trace" in OS.get_cmdline_user_args()

func short(v:Vector3)->Vector3:
    return v.snapped(.01*Vector3.ONE)

func drive()->void:
    var flight:int=g.ball.flight_id
    if examine and watch_attack>=0:
        if g.phase!="live":
            print("   play ends ",g.last_kind," ",g.outcome)
            watch_attack=-1
        elif flight>watch_attack and g.last_team==1 and g.last_kind in ["spike","tip"] and logged_net!=flight:
            logged_net=flight
            var sp:Dictionary=g.strike_log[-1]
            var route:=Air.outgoing(sp.at,sp.v,sp.spin)
            var blockers:=[]
            for k in task_wall:blockers.append(short(g.athletes[k].position))
            print("   shot ",g.last_kind," ball ",short(sp.at)," net ",short(route.net)," speed ",short(sp.v)," players ",blockers," h ",short(g.human.position)," jumping ",g.human.blocking)
        elif logged_net>=0 and flight>logged_net:
            print("   after ",g.last_touch," ",g.last_kind," ",short(g.ball.position))
            watch_attack=-1
    if g.last_touch==g.active and g.last_kind=="spike" and flight!=seen_attack:
        seen_attack=flight
        speed=maxf(speed,g.strike_log[-1].v.length()*3.6)
        if g.human.zone in [2,3,4]:hit_front+=1
    if g.phase=="dead" and seen_landing!=flight:
        seen_landing=flight
        if g.last_touch==g.active and g.winner==0 and g.last_floor.is_finite() and g.last_floor.z<0. and Air.in_bounds(g.last_floor):
            if g.last_kind=="block":kills+=1
            if g.last_kind=="spike" and not g.last_was_net:
                floor_direct+=1
                if g.last_floor.z>=-3. and g.last_speed>=80. and g.floor_incoming.y<-12.:pins+=1
    if g.phase=="live" and g.active in g.cpu.wall and not g.human.airborne and g.human.prep<0.:
        if jumped!=flight and g.cpu.wall_at-g.clock<1.13:
            jumped=flight
            if examine:
                watch_attack=flight
                task_wall=g.cpu.wall.duplicate()
                logged_net=-1
                var role:int=task_wall.find(g.active)
                print("R id ",g.active," role ",role," ETA ",snapped(g.cpu.wall_at-g.clock,.01)," set ",short(g.cpu.predicted)," line ",short(g.cpu.assignments[g.active])," feet ",short(g.human.position))
            tap(KEY_R)
            block_requests+=1
        for k in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]:key(k,false)
        return
    if g.focus and g.active==g.cpu.receiver and g.human.airborne and last_aim!=flight:
        if g.cpu.arrival-g.clock<.233:
            last_aim=flight
            if g.human.zone in [2,3,4] and called_for=="power":motion(.0,24.)
            if g.human.zone in [1,5,6]:motion(-41.,-7.)
    super.drive()

func done()->void:
    blocked=contacted.get("block",0)
    print("Court hits ",hit_front," front / ",speed_log.size()," total | direct ",floor_direct," pins ",pins," | blocks ",block_requests," R, ",blocked," touches, ",kills," kills | top ",snapped(speed,.1))
    check(g.block_points==kills and g.floor_pins==pins,"real court stats")
    check(g.block_touches==blocked and absf(g.top_spike-speed)<.01,"contact stats")
    if g.block_touches>0:check(g.block_points<=g.block_touches,"a stuff requires contact")
    # Some rotations get no sets. Contact-rate thresholds for standard
    # seeds remain in quickplay.gd, tested separately.
    if sets_to_player>=2:await super.done()
    else:await finish_fixture()

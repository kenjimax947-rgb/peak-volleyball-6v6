extends SceneTree
## Start each rally immediately after reception. Force the flat route choice
## before the setter touches the pass; never move bodies or edit flight in play.
## Default: 200 paired fixtures (both teams); short: 16 representative ones.
## edges adds rushed receptions, strict requires every one to connect.
## rank starts all eight skills at Lv.99999 for the attacking team.
## middle tests the legal middle hitter on the pin. detail prints measured
## clearance sampled per tick; contacts are decided by swept collisions.
const Game=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g=Game.new()
var hits:=0
var bodies:=0
var flats:=0
var jumps:=0
var failures:=0
var extremes:=0
var unplayable:=0
var middle_attacks:=0
var detail:="detail" in OS.get_cmdline_user_args()
var strict:="strict" in OS.get_cmdline_user_args()

func measure(p,parts:Array)->float:
    var margin:=INF
    for j in parts:
        margin=minf(margin,g.ball.position.distance_to(p.joints_now[j])-Game.Touch.RADII[j]-Air.R)
    return margin

func _initialize()->void:call_deferred("run")

func trial(i:int,x:float,z:float,t:float,team:int,rotation:int,reserve:bool,lv:int)->void:
    var ranked:bool="rank" in OS.get_cmdline_user_args()
    var id:=714238+i
    var side:=1.-2.*team
    g.rng.seed=id
    for shirt in ([16,1,14,17,20,6] if reserve else [7,12,3,9,11,5]):g.roster.select(shirt)
    g.roster.set_opponent(63 if reserve else 0)
    g.begin(17 if reserve else 9,"match",1,true)
    g.rotations[team]=rotation
    g.lineup()
    for p in g.cpu.players(g,team):
        p.serve_hold=false
        if ranked:
            lv=99999
            p.set_training(lv,lv,lv,lv,lv,lv,lv,lv)
        elif p.shirt_id%6 in [2,5] and p.shirt_id<12:p.set_training(0,0,lv,0)
    g.athletes[g.server].serve_hold=false
    var passer=g.zone_player(team,6)
    var setter=g.zone_player(team,2)
    var src:=Vector3(-1.35*side,1.03,6.19*side)
    var dest:=Vector3(x*side,2.04*setter.model.scale.y,z*side)
    var w:=Vector3(-2.*side,0.,0.)
    var v:=Air.pass_speed(src,dest,t,w)
    g.phase="live"
    g.last_team=team
    g.last_touch=passer.uid
    g.touches=1
    g.last_kind="dig"
    g.last_touch_time=g.clock
    g.last_legal_z=src.z
    g.ball_before=src
    g.ball.hold(src)
    g.ball.launch(v,w)
    g.cpu.observe(g,v,w,"set",setter.uid)
    var b=g.tactics
    b.read_pass(g,.9)
    b._restore_routes(g)
    b._automatic=false
    b.selected=b.FLAT
    b._plan(g)
    b._formation(g)
    var screen:int=b.decoy
    if screen<0 or screen==b.hitter or b.route!=b.FLAT:
        failures+=1
        print("FAIL missing distinct decoy for flat, seed=",id)
        return
    var tag:="seed=%d x=%.2f z=%.2f t=%.2f side=%d rot=%d bench=%s lv=%d decoy=%d"%( [id,x,z,t,team,rotation,reserve,lv,screen] )
    # Compare the nominal run-up time with the coach's production pass
    # budget; only short passes outside that budget can fail to connect.
    var run:float=Air.horizontal(dest-setter.position).length()/6.2+.57
    var rush:bool=t<1.085 and t<run
    if rush:extremes+=1
    var stance:Vector3=g.cpu.stance
    var setter_gap:=INF
    var attack_gap:=INF
    var screen_gap:=INF
    var dist:=""
    var approach:=""
    var brush:=""
    var actual:=""
    var launch:=-1.
    var receiver:=-1
    var jumped:=false
    var first:=Vector3.INF
    for frame in 850:
        await physics_frame
        if screen>=0 and not jumped and g.athletes[screen].airborne:
            jumped=true
            jumps+=1
        if detail and launch<0. and absf(g.clock-t)<.22:
            var delta:=measure(setter,g.Touch.PARTS["set"])
            if delta<setter_gap:
                setter_gap=delta
                dist="setter feet=%s stance=%s ball=%s at=%.3f hands_margin=%.3f"%[setter.position.snappedf(.01),stance.snappedf(.01),g.ball.position.snappedf(.01),g.clock,delta]
        if launch<0. and g.last_kind=="set" and g.last_touch==setter.uid:
            launch=g.last_touch_time
            first=g.ball.position
            receiver=b.hitter
            actual="set part=%d q=%.3f to=%s stance=%s"%[g.strike_log[-1].part,g.strike_log[-1].q,b.target.snappedf(.01),g.cpu.stance.snappedf(.01)]
            if b.used==b.FLAT:flats+=1
        if launch>=0. and detail and receiver>=0:
            var p=g.athletes[receiver]
            var delta:=measure(p,g.Touch.PARTS["spike"])
            if delta<attack_gap:
                attack_gap=delta
                approach="hitter takeoff=%s position=%s contact=%s dt=%.3f hands_margin=%.3f"%[p.takeoff.snappedf(.01),p.position.snappedf(.01),g.ball.position.snappedf(.01),g.clock-launch,delta]
            if screen>=0:
                var middle=g.athletes[screen]
                delta=measure(middle,g.Touch.PARTS["body"])
                if delta<screen_gap:
                    screen_gap=delta
                    brush="screen feet=%s ball=%s dt=%.3f body_margin=%.3f"%[middle.position.snappedf(.01),g.ball.position.snappedf(.01),g.clock-launch,delta]
        if launch>=0. and g.last_touch_time>launch:
            if g.last_touch==receiver and g.last_kind in ["tip","spike"] and g.athletes[receiver].airborne and g.athletes[receiver].zone in [2,3,4]:
                if b.used==b.FLAT and g.ball.position.x*side< -2.25 and g.ball.position.y>2.43:
                    hits+=1
                    if g.athletes[receiver].shirt_id%6 in [2,5]:middle_attacks+=1
                    if detail:print("OK ",tag," ",dist," ",actual," ",approach," ",brush)
                    return
                break
            if g.last_kind=="body":bodies+=1
            break
        if g.phase!="live":break
    if detail:print("DIAG ",tag," ",dist," ",actual," ",approach," ",brush)
    # Preserve the original short feeds. A failed setter chase before the
    # set or a wide ball untouched by anyone is not a decoy collision.
    # Every touch of the wrong teammate, including on a rushed set, fails.
    var late:bool=rush and g.last_touch==setter.uid and (g.last_kind=="body" and launch<0. or g.last_kind=="set" and launch>=0. and g.phase=="dead")
    var untouched:bool=rush and launch<0. and g.strike_log.is_empty() and g.phase=="dead"
    var adjusted:bool=rush and b.used==b.HIGH and g.last_touch==receiver and g.last_kind in ["tip","spike"]
    var err:bool=strict or not (late or adjusted or untouched)
    if err:failures+=1
    else:unplayable+=1
    print("FAIL " if err else "RUSH ",tag," part=",(g.strike_log[-1].part if not g.strike_log.is_empty() else -1)," first=",first.snappedf(.01)," launch=",launch," used=",b.used," hitter=",receiver," collided=",g.last_touch," kind=",g.last_kind," at=",g.ball.position.snappedf(.01)," dt=",snappedf(g.clock-launch,.001)," jumped=",jumped," cause=",g.outcome)

func run()->void:
    root.add_child(g)
    g.setup_world(false,9417)
    var i:=0
    var args:=OS.get_cmdline_user_args()
    if "middle" in args:
        for row in [[0,2,true,0],[1,5,false,0],[0,2,false,40],[1,5,true,20]]:
            for x in [.62,1.23,1.7]:
                await trial(200+i,x,1.43,1.27,row[0],row[1],row[2],row[3])
                i+=1
        if middle_attacks!=i:failures+=1
        print("Middle as hitter ",middle_attacks," of ",i," bodies ",bodies," Failures: ",failures)
        quit(1 if failures else 0)
        return
    if "edges" in args:
        for row in [[1.43,20,1.18],[1.25,10,.98],[1.55,40,1.47],[1.37,20,1.04]]:
            for x in [1.18,-1.65,-1.3,-.85,-.35,.0,.62,1.63]:
                await trial(66+i,x,row[0],row[2],0,0,true,row[1])
                i+=1
            print("tested ",i," flats ",flats," hits ",hits," bodies ",bodies," jumps ",jumps)
        print("Rush feeds ",extremes," missed/adjusted ",unplayable," middle as hitter ",middle_attacks," Failures: ",failures)
        quit(1 if failures else 0)
        return
    for row in [[0,0,false,0],[0,0,true,0],[0,0,true,20],[1,0,true,0],[0,3,false,0],[1,3,false,60],[0,1,true,0],[0,0,true,160]]:
        for z in [.96,1.17,.79,1.43,1.78]:
            for x in [.78,1.18,1.63,.27,2.15]:
                if "short" not in args or i%25 in [6,16]:
                    await trial(i,x,z,1.18,row[0],row[1],row[2],row[3])
                i+=1
        print("tested ",hits+failures," flats ",flats," hits ",hits," bodies ",bodies," jumps ",jumps)
    var expected:=16 if "short" in args else 200
    if hits!=expected or jumps*2<expected:
        failures+=1
        print("FAIL ordinary flat coverage ",hits," jumps ",jumps," expected ",expected)
    print("Middle as hitter ",middle_attacks," Failures: ",failures)
    quit(1 if failures else 0)


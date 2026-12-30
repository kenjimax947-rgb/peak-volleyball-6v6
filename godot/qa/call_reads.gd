extends SceneTree
## Fixed reception snapshots for counterfactual play selection. See
## qa/call_match.gd for live-ball verification including actual movement.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g:=Rally.new()
var b=g.tactics
var failures:=0
var checks:=0
const LEFT=[-.12,.53,3.36]
const CENTRE=[-3.52,-3.13,3.38]
const RIGHT=[-3.46,-.12,-.62]
const WALL=[-3.54,-.09,3.42]

func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
    checks+=1
    if not ok:
        failures+=1
        print("FAIL ",msg)

func shade(xs:Array,team:int=0)->void:
    for i in 3:
        var defender=g.zone_player(1-team,2+i)
        defender.position=Vector3(xs[i],0,-.53)*(1. if team==0 else -1.)
        defender.velocity=Vector3.ZERO

func read(tag:String,xs:Array,team:int=0,depth:float=1.53,q:float=.94,player:int=-1,spent:int=-1)->void:
    g.begin(9 if player<0 else player,"match",1,player<0)
    g.rng.seed=485
    g.phase="live"
    g.last_team=team
    g.last_kind="dig"
    g.touches=1
    g.last_touch=team*6+4
    var side:=1. if team==0 else -1.
    var setter=g.athletes[team*6+1]
    if spent>=0:g.stamina.spend(g.athletes[spent].member_id,98.)
    shade(xs,team)
    var start:=Vector3(-2.2*side,1.09,5.35*side)
    var at:=Vector3(.92*side,2.04*setter.model.scale.y,depth*side)
    var spin:=Vector3(1.85*side,.63,-1.17)
    g.ball.hold(start)
    g.cpu.observe(g,Air.pass_speed(start,at,1.37,spin),spin,"set",setter.uid)
    var before:Vector3=g.ball.position
    b.read_pass(g,q)
    check(before==g.ball.position and g.ball.linear_velocity==Vector3.ZERO,"read altered the real ball")
    check(b.hitter!=setter.uid and b.hitter in range(6*team,6*team+6),"same team")
    var runner=g.athletes[b.hitter]
    check(runner.shirt_id<12 and (runner.zone in [1,5,6])==(b.route==b.PIPE),"legal hitter")
    check(g.cpu.routes.feet.has(b.hitter) and g.cpu.support.has(b.hitter) and b.runners[b.hitter]==b.route,"ready on first pass")
    check(b.call_hud(g).is_empty()==(team==1),"home cues only")
    var old_target:Vector3=b.target
    var old_spot:Vector3=runner.position
    runner.position.x+=.84
    check(old_target==b._window(g),"target follows runner")
    runner.position=old_spot
    print(tag," ",b.NAMES[b.route]," #",runner.number()," ",b.reason," cover ",b.decoy," ",b.target.snappedf(.01))

func run()->void:
    root.add_child(g)
    g.setup_world(false,1439)
    read("open left",LEFT)
    check(b.route==b.FLAT,"flat on empty left")
    check(b.decoy>=0 and b.runners[b.decoy]==b.QUICK and b.decoy!=b.hitter,"middle covers the pin")
    read("open middle",CENTRE)
    check(b.route==b.QUICK,"attack the seam")
    read("open right",RIGHT)
    check(b.route==b.BACK,"back set on empty right")
    read("pinned front",WALL)
    check(b.route==b.PIPE,"pipe behind the covered front row")
    read("off net",CENTRE,0,3.62)
    check(b.route==b.HIGH,"high off net")
    read("poor control",RIGHT,0,1.53,.39)
    check(b.route==b.HIGH,"poor contact -> safe high")
    read("tired middle",CENTRE,0,1.53,.94,-1,2)
    check(b.hitter!=2,"rest exhausted middle")
    read("away mirror",LEFT,1)
    check(b.route==b.FLAT and b.target.x>2.5 and b.target.z<0.,"away mirrored")
    read("reconsider",LEFT)
    var initial:int=b.route
    shade([-3.6,-3.46,3.47])
    g.clock+=.41
    b.tick(g)
    check(b.changed and b.route!=initial and b.reason=="避开并拦","respond to real double block")
    var switched:int=b.route
    shade(LEFT)
    g.clock+=.39
    b.tick(g)
    check(b.route==switched,"no route oscillation")
    read("request",CENTRE,0,1.53,.94,9)
    check(b.hitter!=g.active,"first look preferred quick")
    g.command("call")
    check(b.hitter==g.active and b.reason=="响应要球","respect a player's request")
    g.clock+=.21
    b.tick(g)
    for i in 12:b.tick(g)
    var count:=0
    for event in g.events:
        if event.tag=="play_call":
            count+=1
            check(event.route==b.route and event.hitter==b.hitter,"spoken call matches latest decision")
    check(count==1,"only the confirmed request is spoken")
    read("override",CENTRE,0,1.53,.94,12)
    check(b.selected==0 and b.route==b.QUICK,"user setter can auto-read")
    b.choose(g,3)
    check(b.route==b.BACK and b.selected==3 and b.reason=="手动选线","manual override")
    b.choose(g,0)
    check(b.route==b.QUICK and b.selected==0,"return to read")
    read("late change",LEFT,0,1.53,.94,12)
    b.choose(g,b.FLAT)
    g.clock+=.21
    b.tick(g)
    check(g.events.back().get("route")==b.FLAT,"spoke flat")
    g.clock=g.cpu.arrival-.04
    b.choose(g,b.HIGH)
    b.tick(g)
    b.release(g,.95)
    check(g.events.back().get("route")==b.HIGH and b.route==b.HIGH,"final spoken call corrected at contact")
    read("confirm existing call",RIGHT,0,1.53,.94,3)
    check(b.hitter==g.active and b.route==b.BACK,"middle sent right")
    var fixed:Vector3=g.approach_target()
    shade(CENTRE)
    g.command("call")
    check(b.route==b.BACK and g.approach_target()==fixed,"accepting a call keeps the same lane")
    read("cover the pin",CENTRE,0,3.5,.94,3)
    check(b.route==b.HIGH and b.decoy<0 and g.active!=b.hitter,"middle covers high ball")
    check(g.approach_target()==g.cpu.support[g.active] and g.approach_name()=="保护攻手","follow cover position")
    read("libero",LEFT,0,1.53,.94,18)
    check(not g.command("call") and b.hitter!=g.active,"no libero attack")
    g.paused_play=true
    check(b.call_hud(g).is_empty(),"pause")
    g.paused_play=false
    g.replaying=true
    check(b.call_hud(g).is_empty(),"replay")
    g.lineup()
    check(b.call_hud(g).is_empty() and b.setter<0 and b.runners.is_empty(),"next rally clears runners")
    print(checks," read checks. Failures: ",failures)
    quit(int(failures>0))

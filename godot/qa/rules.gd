extends SceneTree
## Integration checks for rotation, training and continuous player contact.
const Game=preload("res://rally.gd")
const Touch=preload("res://touch.gd")
var g=Game.new()
var failures:=0

func _initialize()->void:call_deferred("run")

func check(ok:bool,why:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",why)

func run()->void:
    root.add_child(g)
    g.setup_world(false,7922)
    for jersey in g.SHIRTS:
        g.begin(jersey,"match")
        var id:int=g.active
        var order:=[]
        for r in 6:
            g.rotations[0]=r
            g.lineup()
            var team:={}
            var zones:={}
            for p in g.athletes.slice(0,6):
                team[p.member_id]=true
                zones[p.zone]=true
            check(team.size()==6 and zones.size()==6,"unique players and zones")
            var slot:int=(2 if r in [2,3,4] else 5) if jersey==18 else id
            var replaced:bool=slot in [2,5] and (slot-r+6)%6 in [4,5]
            check(g.human.uid==slot and g.human.number()==(18 if replaced else g.Roster.number(g.roster.starters[slot])),"control follows the actual player in this slot")
            if g.human.number()==18:
                check(g.human.zone in [5,6],"serving team libero stays clear of position 1")
                check(not g.command("call") and not g.pass_call,"libero excluded from attack")
            order.append(g.athletes[g.server].shirt_id)
        check(order==[0,1,2,3,4,5],"server sequence "+str(order))
    print("Rotation: %d choices x 6 rotations"%g.SHIRTS.size())
    g.begin(9,"match")
    var libero=g.athletes[11]
    check(libero.shirt_id==13,"away libero present")
    libero.reset_at(Vector3(0,.002,-1.12))
    check(g.cpu.setter(g,1,6)==7,"do not mistake the away libero for the designated setter")
    g.begin(9,"spike")
    await physics_frame
    g.human.reset_at(Vector3(2.5,.01,4.38))
    g.command("call")
    g.last_team=1
    g.last_kind="block"
    g.point(0,"出界")
    check(g.successes==0,"an untouched training feed cannot be a winner")
    var old:Vector3=g.human.position
    g.lineup()
    check(g.human.position.distance_to(old)<.015,"keep attack position")
    check(g.athletes.filter(func(p):return p.visible).size()==2,"empty drill court")
    g.training_defense=true
    g.feed_style=2
    g.lineup()
    check(g.athletes.filter(func(p):return p.visible).size()==8,"opposed drill")
    for i in 248:await physics_frame
    check(g.phase=="live" and g.cpu.wall.size()>0,"opposing block enabled during automatic feed")
    # Dedicated referee fixtures. Do not bypass human control in a play test.
    g.begin(9,"match")
    g.phase="live"
    g.last_team=1
    g.last_kind="serve"
    g.last_touch=6
    g.touches=2
    g.ball.freeze=false
    g.ball.in_play=true
    g.ball.linear_velocity=Vector3(0,1,12)
    var data:={"time":.5,"part":6,"normal":Vector3.FORWARD,"hv":Vector3.ZERO,"gap":0.,"kind":"block","id":3}
    g._resolve(data)
    check(g.phase=="dead" and g.winner==1 and g.outcome=="拦发球违例","no service block")
    g.begin(9,"match")
    g.phase="live"
    g.last_team=1
    g.last_touch=6
    g.last_kind="spike"
    g.touches=3
    g.ball.freeze=false
    g.ball.in_play=true
    g.ball.linear_velocity=Vector3(0,.0,-4.)
    data.kind="body"
    g._resolve(data)
    check(g.touches==3 and g.phase=="live" and g.last_touch==6,"separating contact ignored")
    var p=g.human
    var chest:Vector3=p.joints_now[13]
    p.start_move("dig",chest)
    g.ball.position=chest+Vector3.FORWARD*.22
    g.ball_before=chest+Vector3.FORWARD*.35
    g.ball.linear_velocity=Vector3(0,0,12)
    g._contact()
    check(g.last_kind=="body" and g.last_touch==3 and g.ball.flight_id>0,"chest still active during arm wind-up")
    var n:=Vector3.FORWARD
    var j:=Touch.striking_impulse(n*9.,n,n*2.,1.6,.33,.36)
    check(j.length()<.0001,"separating palm supplies no energy")
    var k:=Touch.striking_impulse(Vector3(0,4,2),n,n*12.,1.6,.33,.36)
    check(k.dot(n)>0. and absf(k.y)<=.36*k.dot(n)+.0001,"friction cone")
    print("Rules failures: ",failures)
    quit(1 if failures else 0)

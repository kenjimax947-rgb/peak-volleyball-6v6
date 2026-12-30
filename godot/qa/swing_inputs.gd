extends "res://qa/pad_play.gd"
## Mouse, J and a virtual gamepad must reach the same control path. Mixed
## releases, menu interruptions and aim changes must not replay a command.
var strikes:=0

func use(source:String,down:bool)->void:
    if source=="pad":press(JOY_BUTTON_A,down)
    elif source=="key":key(KEY_J,down)
    else:button(down)

func attack(source:String,choice:int,interrupt:bool=false,move:bool=false)->void:
    g.menu_action("assist0")
    await stage(9,1,23071)
    var s=g.assist.swing
    check(not s.held and s.chosen<0 and not g.assist.down,"fresh input state")
    use(source,true)
    var id:String=s.source
    check(s.held and id!="" and g.assist.down,"armed "+source)
    check(s.release_key()=={"mouse":"左键","pad":"A","key":"J"}[source],"prompt matches owner")
    var released:=false
    var tested:=false
    var nudged:=false
    var time:=.0
    var paused_at:=.0
    var labels:={}
    for step in 1250:
        await physics_frame
        var eta:float=g.cpu.arrival-g.clock
        if s.reading(g):
            var sample:int=s.choice(g)
            if sample>=0:labels[sample]=true
            time+=g.get_physics_process_delta_time()
            if not tested and eta<.34:
                tested=true
                var other:="mouse" if source!="mouse" else "key"
                use(other,true)
                use(other,false)
                check(s.held and s.source==id and s.chosen==-1 and g.assist.down,"wrong release "+source)
                check(s.release_key()=={"mouse":"左键","pad":"A","key":"J"}[source],"prompt stays with owner")
                if interrupt:
                    paused_at=g.clock
                    tap(KEY_ESCAPE)
                    check(g.paused_play and not s.held and not g.assist.down,"pause clears hold")
                    use(source,false)
                    released=true
                    for frame in 9:await process_frame
                    check(not s.reading(g) and g.clock==paused_at,"frozen decision time")
                    tap(KEY_ESCAPE)
                    check(not g.paused_play and s.chosen<0,"resume does not select")
            if move and eta<.31 and not nudged:
                nudged=true
                tap(KEY_3)
                check(g.plan.lane==3,"new attack lane")
                var aim:float=g.shot_yaw
                motion(-49.,0.)
                check(g.plan.lane==0 and absf(g.shot_yaw-aim)>.032,"free wrist overrides lane")
            if not released and sample==choice and eta<=[.32,.245,.159][choice]:
                use(source,false)
                released=true
                check(s.chosen==choice and not s.held and not g.assist.down,"source release "+source)
        if g.phase=="dead":break
    if not released:use(source,false)
    await physics_frame
    check(tested and released and g.phase=="dead","completed input "+source)
    check(g.airborne_hits==1 and g.attack_report.rows.size()==1,"no duplicate swing "+source)
    if not g.strike_log.is_empty():
        var ev:Dictionary=g.strike_log.back()
        var label:String=ev.get("timing","")
        if interrupt:check(label=="","no stale choice on resume")
        else:check(label==s.LABELS[choice],"timing observed on actual shot "+source)
        strikes+=1
        print("Device ",source," interrupt ",interrupt," labels ",labels.keys()," shot ",label," ",ev.take," km/h ",snappedf(ev.v.length()*3.6,.1))
    for step in 320:
        if g.phase=="ready":break
        await physics_frame
    check(s.actor<0 and s.chosen<0 and not g.assist.down,"nothing crosses the whistle")
    check(g.phase=="ready" and g.airborne_hits==1,"next feed waits for input")

func run()->void:
    await setup()
    await attack("pad",0)
    await attack("key",1)
    await attack("mouse",2)
    await attack("mouse",1,true)
    await attack("mouse",1,false,true)
    check(strikes==5,"all sources")
    for style in [1,2]:
        g.assist.choose(style)
        button(true)
        check(not g.assist.swing.held and g.assist.swing.chosen<0,"manual controls keep direct timing")
        button(false)
        await stage(9,1,23071)
    await finish_fixture()

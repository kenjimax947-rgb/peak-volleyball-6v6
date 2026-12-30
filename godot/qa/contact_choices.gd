extends "res://qa/fixture.gd"
## Compare actual hits with the same set. Commands use the normal mouse,
## keyboard and controller dispatch. No ball, player, score or clock edits.
const Air=preload("res://air.gd")
const MODES=["tap","rise","snap","roll","hold","power","cut","tip","swap","left","right"]
var base:=false
var draws:={}
var batch:=23071
var visuals:=false
var picture:={}
var in_progress:=false

func snap(id:String)->void:
    if not visuals or picture.has(id) or in_progress:return
    picture[id]=true
    in_progress=true
    await grab("feel34/choices/"+id)
    in_progress=false

func shot(id:String)->Dictionary:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("assist0")
    g.rng.seed=batch
    g.training_defense=false
    tap(KEY_ENTER)
    for i in 16:await physics_frame
    if id=="tap" and visuals:
        await grab("feel34/choices/start")
    var waiting:=id!="tap"
    var aimed:=false
    if waiting:button(true)
    else:click()
    var release_at:float={"rise":.349,"snap":.244,"roll":.154,"hold":-.2}.get(id,.262)
    var notes:={}
    var commit:=INF
    var issued:=false
    var preview:=Vector3.INF
    var at0:=Vector3.INF
    var jump:=.0
    var prev:Vector3=g.human.position
    var worst:=.0
    var contacts:=0
    var saw_net:=false
    var start_flight:=-1
    for step in 1260:
        await physics_frame
        var eta:float=g.cpu.arrival-g.clock
        var p=g.human
        if g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty=="spike":
            if not at0.is_finite():
                at0=g.cpu.predicted
                start_flight=g.ball.flight_id
            if not aimed and id in ["left","right"] and eta<.54:
                tap(KEY_1 if id=="left" else KEY_3)
                aimed=true
            if not issued and id in ["power","cut","tip","swap"] and eta<.29 and p.airborne:
                if id in ["power","swap"]:tap(KEY_E)
                elif id=="cut":tap(KEY_Q)
                else:click(MOUSE_BUTTON_RIGHT)
                issued=true
            if id=="swap" and eta<.188 and p.action=="" and issued:
                click(MOUSE_BUTTON_RIGHT)
                issued=false
                id="changed"
            if waiting and eta<=release_at and p.airborne:
                button(false)
                waiting=false
            if jump==.0 and p.prep>=0.:jump=eta
            if not is_finite(commit) and p.action in ["spike","tip"]:commit=eta
            if p.airborne and eta<.367 and eta>.298:snap(id+"-lift")
            if p.airborne and eta<.236 and eta>.193:snap(id+"-press")
            if p.airborne and eta<.148 and eta>.1:snap(id+"-fall")
            if p.airborne and eta<.081 and eta>.025 and not p.contact_used:
                var forecast:Dictionary=g.projected_shot()
                if not forecast.is_empty():preview=forecast.get("p",Vector3.INF)
        if not notes.is_empty() and g.ball.position.z<-.1:saw_net=true
        if notes.is_empty() and g.airborne_hits>0:
            contacts=g.airborne_hits
            notes=g.strike_log.back().duplicate(true)
            if visuals:snap(id+"-hit")
        worst=maxf(worst,Air.horizontal(prev-p.position).length())
        prev=p.position
        if g.phase in ["dead","end"]:break
    if waiting:button(false)
    if visuals:
        for j in 14:await process_frame
        if id in ["tap","rise","roll","snap"]:await grab("feel34/choices/"+id+"-result")
    check(g.phase=="dead" and start_flight>=0,id+" completes real attack")
    check(worst<.131,id+" no foot warp")
    check(g.airborne_hits==1 and contacts==1 and notes.get("move","") in ["spike","tip"],id+" one hand contact")
    if notes.is_empty():return {}
    var drop:Vector3=g.last_floor
    var diff:float=Air.horizontal(preview-drop).length() if preview.is_finite() and drop.is_finite() else -1.
    print("SHOT ",id," set ",at0.snappedf(.01)," jump ",snapped(jump,.001)," commit ",snapped(commit,.001)," ",notes.take," ",notes.get("timing","")," v ",notes.v.snappedf(.01)," kmh ",snapped(notes.v.length()*3.6,.1)," spin ",notes.spin.snappedf(.1)," hit ",notes.at.snappedf(.01)," floor ",drop.snappedf(.01)," preview delta ",snapped(diff,.01)," net ",saw_net," ",g.outcome)
    return {"in":at0,"hit":notes.at,"v":notes.v,"take":notes.take,"timing":notes.get("timing",""),"floor":drop,"over":saw_net,"error":diff,"eta":commit,"q":notes.q}

func run()->void:
    var args:=OS.get_cmdline_user_args()
    base="base" in args
    visuals="images" in args and DisplayServer.get_name()!="headless"
    if visuals:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"feel34/choices"))
    if args.size() and args[0].is_valid_int():batch=int(args[0])
    await setup()
    for id in MODES:
        if "short" in args and id not in ["tap","rise","snap","roll","hold"]:continue
        draws[id]=await shot(id)
    if not base and not failures:verify()
    await finish_fixture()

func verify()->void:
    for id in draws:
        var record:Dictionary=draws[id]
        check(draws.tap["in"].distance_to(record["in"])<.001,"same initial set "+id)
        if id in ["tap","rise","snap","roll","hold"]:
            check(record.over and record.floor.is_finite() and record.floor.z<0. and Air.in_bounds(record.floor),"legal flight "+id)
            check(record.error>=.0 and record.error<.47,"projection follows real wrist "+id)
    check(draws.rise.eta>draws.snap.eta and draws.snap.eta>draws.roll.eta,"arm phases have different real lead")
    check(draws.rise.timing!=draws.roll.timing and draws.snap.timing!=draws.rise.timing,"independent release decisions")
    check(draws.snap.v.length()>draws.roll.v.length()*1.27,"roll trades pace")
    check(draws.rise.floor.distance_to(draws.snap.floor)>.63,"early and high are different shots")
    check(draws.roll.floor.distance_to(draws.rise.floor)>1.1,"roll drops shorter")
    if draws.has("swap"):
        check(draws.swap.take=="tip" and draws.power.take=="power" and draws.cut.take=="cut","explicit moves and late fake")
        check(draws.left.floor.x+2.65<draws.right.floor.x,"flight can be redirected")

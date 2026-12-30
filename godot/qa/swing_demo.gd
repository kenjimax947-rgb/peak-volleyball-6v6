extends "res://qa/fixture.gd"
## A reproducible court film and integration test. Use three starts with the
## same seed to compare the first delivery, then finish a normal basket.
## Only the game clock drives motion. No score, flight or positioning writes.
const OUT_DIR="feel34/swing"
const Air=preload("res://air.gd")
var game_seed:=23071
var captured:=false
var guarded:=false
var film:=false
var compare:=false
var keep_holding:=false
var small:=false
var folder:=""
var checked_reads:=0
var order:=[]
var initial:=[]
var turns:={}
var now_saving:=false
var seen:={}

func cue(title:String)->void:
    print("CUE ",Engine.get_process_frames()," ",title)

func take(id:String)->void:
    if not captured or seen.has(id) or now_saving:return
    now_saving=true
    seen[id]=true
    await grab(folder+"/"+id)
    now_saving=false

func pause_frames(n:int)->void:
    for step in n:await process_frame

func start()->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("assist0")
    if g.training_defense!=guarded:g.menu_action("defense")
    g.rng.seed=game_seed
    if initial.is_empty():
        if captured:await take("lobby")
        if film:await pause_frames(78)
    tap(KEY_ENTER)
    for tick in 45:
        await physics_frame
        if g.phase=="ready":return
    check(false,"opening ready state")

func play_shot(choice:String,which:int,lane:int=0)->void:
    if keep_holding:
        choice="soft"
        lane=0
    if g.phase!="ready":
        check(false,"waiting for the next set")
        return
    var name_id:String=g.approach_name()
    var slot:=str(which)+"-"+choice
    if which>0:order.append(name_id)
    cue(slot+" "+name_id)
    for tick in (90 if film else 14):await physics_frame
    var old_count:int=g.airborne_hits
    var start_index:int=g.strike_log.size()
    var waiting:=choice!="tap"
    if waiting:button(true)
    else:click()
    var release_at:float={"early":.34,"press":.238,"soft":.159,"cut":.22,"fake":.174}.get(choice,.255)
    var read_once:=false
    var s=g.assist.swing
    var set_at:=Vector3.INF
    var input_lane:=false
    var switch_step:=0
    var own:Dictionary={}
    for tick in 1310:
        await physics_frame
        if g.phase=="dead":break
        if g.phase!="live":continue
        var left:float=g.cpu.arrival-g.clock
        if g.cpu.receiver==g.active and g.cpu.duty=="spike":
            if not set_at.is_finite():set_at=g.cpu.predicted
            if lane and not input_lane and left<.58:
                tap([KEY_1,KEY_2,KEY_3][lane-1])
                input_lane=true
                check(g.plan.lane==lane,"lane set by player")
            if g.cpu.wall_label(g)!="" and left<.37 and not read_once:
                read_once=true
                checked_reads+=1
                if captured and left<.35:take(slot+"-wall")
            if s.reading(g) and left<.332 and left>.31:take(slot+"-rise")
            if s.reading(g) and left<.247 and left>.199:take(slot+"-wrist")
            if choice=="fake" and switch_step==0 and left<=.291 and g.human.airborne:
                tap(KEY_E)
                switch_step=1
            if not keep_holding and waiting and g.human.airborne and left<=release_at:
                if choice=="fake":click(MOUSE_BUTTON_RIGHT)
                if choice=="cut":tap(KEY_Q)
                button(false)
                waiting=false
                cue("release "+slot+" "+str(snappedf(left,.001)))
            if s.chosen>=0 and left<.212:take(slot+"-lock")
        if own.is_empty() and g.airborne_hits>old_count and g.strike_log.size()>start_index:
            own=g.strike_log[-1].duplicate()
            cue("contact "+slot+" "+str(snappedf(own.v.length()*3.6,.1)))
    if waiting:button(false)
    check(g.phase=="dead","reaches dead ball on "+slot)
    # A Jolt collision may arrive before the node's _physics_process drains
    # this tick's point event. Read the displayed report on the next tick.
    await physics_frame
    if which<=1:initial.append(set_at)
    if not own.is_empty():
        turns[slot]=own
        check(own.id==g.active and g.airborne_hits==old_count+1,"one actual hand hit "+slot)
        if choice=="fake":check(own.move=="tip","show power then change hands to a tip")
        if choice=="cut":check(own.take=="cut","manual cut stays armed")
        if choice in ["early","press","soft"]:
            var expect:String={"early":"抢点平打","press":"高点压腕","soft":"收力轻打"}[choice]
            check(own.timing==expect,"held release "+slot+" got "+str(own.timing))
    else:check(false,"missing player contact on "+slot)
    check(g.attack_report.rows.size()==g.attempts,"one result per finished attempt")
    var r:Dictionary=g.attack_report.rows[-1] if not g.attack_report.rows.is_empty() else {}
    if r.has("speed") and not own.is_empty():
        check(absf(r.speed-own.v.length()*3.6)<.01,"report speed belongs to this contact")
    print("ACT ",slot," from ",name_id," plan ",set_at.snappedf(.01)," lane ",lane," ",r.get("label","?")," ",snappedf(r.get("speed",.0),.1)," km/h ",r.get("result","?")," floor ",g.last_floor.snappedf(.01))
    if captured or film:
        for tick in 37:await physics_frame
        if captured and (which<=1 or guarded):await take(slot+"-result")
    if which<1:
        if film:await pause_frames(46)
        return
    for tick in 380:
        if g.phase in ["ready","end"]:break
        await physics_frame

func run()->void:
    var args:=OS.get_cmdline_user_args()
    guarded="guard" in args
    captured="images" in args and DisplayServer.get_name()!="headless"
    film="movie" in args
    compare=film or "compare" in args
    keep_holding="hold" in args
    small="small" in args
    folder=OUT_DIR+("-w" if guarded else "")+("-small" if small else "")
    if captured:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+folder))
    if args.size() and args[0].is_valid_int():game_seed=int(args[0])
    if small:root.size=Vector2i(800,450)
    await setup()
    if compare:
        await start()
        await play_shot("early",-1)
        await start()
        await play_shot("press",0)
    await start()
    await play_shot("soft",1)
    if compare:
        check(initial[0].distance_to(initial[1])<.001 and initial[1].distance_to(initial[2])<.001,"identical first delivery")
    for i in range(2,9):
        if g.phase!="ready":break
        var choice:String={"二号位背传":"press","中路后攻":"early","近体快":"press","平拉开":"cut","右翼后攻":"tap","短平快":"fake","开网高球":"early"}.get(g.approach_name(),"press")
        var direction:int={"二号位背传":3,"中路后攻":1,"近体快":2,"平拉开":3,"右翼后攻":2,"短平快":1,"开网高球":2}.get(g.approach_name(),0)
        if i in [2,5] and not small:tap(KEY_F5)
        await play_shot(choice,i,direction)
    cue("end "+str(g.successes)+" of "+str(g.attempts))
    print("GROUP ",g.successes,"/",g.attempts," hit ",g.airborne_hits," wall ",checked_reads," marks ",g.attack_report._marks.size()," routes ",order)
    check(g.phase=="end" and g.attempts==8 and g.attack_report.rows.size()==8,"full group results")
    var kinds:={}
    var count:=0
    for title in order:kinds[title]=true
    for row in g.attack_report.rows:
        if row.floor.is_finite():
            count+=1
            check(row.success and Air.in_bounds(row.floor) and row.floor.z<=0.,"honest direct landing")
    var defensive:=0
    for row in g.attack_report.rows:
        if row.defense.is_finite():
            defensive+=1
            check(not row.floor.is_finite(),"only one marker per attack")
    check(count+defensive==g.attack_report._marks.size(),"direct or first opponent contact only")
    if guarded:check(defensive>0,"first defense positions shown")
    check(kinds.size()==8,"eight distinct opportunities")
    if guarded:check(checked_reads>0,"live defence can be seen")
    if captured:
        await pause_frames(7)
        await take("chart")
        for id in ["replay","start","upgrade","back"]:
            check(id in g.screen.hitboxes,"result control "+id)
        await ui("replay")
        await pause_frames(10)
        check(g.replaying,"real replay opens from result")
        if g.replaying:g.end_replay()
        await pause_frames(5)
        check(g.phase=="end" and g.attack_report.rows.size()==8,"no duplicates on replay")
        await ui("start")
        check(g.phase=="ready" and g.attack_report.rows.is_empty(),"new basket reset")
    if film:await pause_frames(252)
    await finish_fixture()

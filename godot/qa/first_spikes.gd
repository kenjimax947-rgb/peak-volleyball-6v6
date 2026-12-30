extends "res://qa/fixture.gd"
## Beginner input sequences. No reading the intended foot position to steer,
## no teleporting, no artificial launch and no exact per-flight aim correction.
## Default tests two full sets of eight plus single-shot edge cases.
## -- quick tests one of each. -- baseline logs old-build difficulty.
const Air=preload("res://air.gd")
var quick:=false
var baseline:=false

func sequence(kind:String,count:int)->void:
    if g.phase!="menu":
        if g.phase!="end":tap(KEY_ESCAPE)
        g.menu_action("back")
    g.menu_action("mode1")
    g.menu_action("shirt9")
    g.menu_action("assist2" if kind=="manual" else "assist0")
    tap(KEY_ENTER)
    var hits:=0
    var crossed:=0
    var points:=0
    var taken:=0
    for i in count:
        for wait in 360:
            if g.phase=="ready":break
            await physics_frame
        if g.phase!="ready":break
        for settle in 15:await physics_frame
        var start:Vector3=g.human.position
        var target:Vector3=g.approach_target()
        var previous:=start
        var initial:float=Air.horizontal(target-start).length()
        var contacts:int=g.airborne_hits
        var hold:=kind in ["hold","away","coarse","manual","mouse"]
        if kind=="away":key(KEY_D,true)
        if kind=="coarse":
            key(KEY_A,true)
            key(KEY_W,true)
        if hold:button(true)
        else:click()
        var live:=-1.
        var jump_input:=false
        var swung:=false
        var mouse_input:=false
        var jump_gap:=INF
        var net:=false
        var max_step:=.0
        var now:float=g.clock
        for tick in 1450:
            await physics_frame
            var here:Vector3=g.human.position
            max_step=maxf(max_step,Air.horizontal(here-previous).length())
            previous=here
            if g.phase=="live" and live<0.:live=g.clock
            if kind=="coarse" and g.clock-now>.194:
                key(KEY_A,false)
                key(KEY_W,false)
            if kind=="space" and live>=0.:
                if not jump_input and g.clock-live>.575:
                    tap(KEY_SPACE)
                    jump_input=true
                if not swung and g.clock-live>1.07:
                    click()
                    swung=true
            if g.human.airborne:
                if not is_finite(jump_gap):jump_gap=Air.horizontal(here-target).length()
                if kind=="mouse" and not mouse_input and g.human.jump_clock>.17:
                    motion(30.,-14.)
                    mouse_input=true
            if g.airborne_hits>contacts and g.ball.position.z<-.1:net=true
            if g.phase=="dead":break
        if hold:button(false)
        for k in [KEY_A,KEY_W,KEY_D]:key(k,false)
        taken+=1
        var hit:bool=g.airborne_hits>contacts
        hits+=int(hit)
        crossed+=int(net)
        points+=int(g.success_this_point)
        var drive:=Air.horizontal(previous-start)
        print(kind," ",i+1," gap ",snapped(initial,.01)," run ",drive.snapped(Vector3.ONE*.01)," jump gap ",snapped(jump_gap,.01)," hit ",hit," crossed ",net," ",g.outcome)
        check(max_step<.13 and g.phase=="dead",kind+" real footwork and completed rally")
        if kind=="away":check(drive.x>.3 and not hit,"reverse input overrides automatic run")
        if kind=="manual":check(drive.length()<.01 and not hit,"manual mode cannot pull the hitter")
        if kind=="space":check(jump_input and swung,"both delayed commands issued")
        if kind=="mouse":check(mouse_input,"mouse drift during jump")
    print("SUMMARY ",kind," ",taken," hits ",hits," over ",crossed," won ",points)
    check(taken==count,kind+" all trials attempted")
    if not baseline and kind not in ["manual","away"]:
        check(hits>=ceili(count*.875) and crossed>=ceili(count*.75),kind+" reachable for a new player")

func idle_match()->void:
    tap(KEY_ESCAPE)
    g.menu_action("back")
    g.menu_action("mode0")
    g.menu_action("shirt9")
    g.menu_action("assist0")
    tap(KEY_ENTER)
    var rallies:=0
    var routed:=0
    var jumping:=false
    var last_phase:String=g.phase
    for tick in 4800:
        await physics_frame
        if g.phase=="ready" and g.server==g.active:break
        if g.phase=="live" and g.cpu.duty=="spike" and g.cpu.receiver==g.active:routed+=1
        jumping=jumping or g.human.airborne
        if g.phase=="dead" and last_phase!="dead":
            rallies+=1
            if rallies>=3 or routed>0:break
        last_phase=g.phase
    print("IDLE rallies ",rallies," targeted frames ",routed," jumped ",jumping," hits ",g.airborne_hits)
    check(g.mode=="match" and rallies>0 and not jumping and g.airborne_hits==0,"match idle cannot auto-spike")

func run()->void:
    await setup()
    quick="quick" in OS.get_cmdline_user_args()
    baseline="baseline" in OS.get_cmdline_user_args()
    check(g.assist.enabled,"new profile defaults to assisted")
    for kind in ["hold","tap","space","coarse","mouse","away","manual"]:
        await sequence(kind,8 if not quick and kind in ["hold","tap"] else 1)
    await idle_match()
    await done()

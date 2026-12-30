extends "res://qa/play.gd"
## Headless 30 fps: --script qa/block_trials.gd -- [3|9|all] [8] [seed]
## Same attack seed for every timing. No movement except keyboard input.
## A return is counted only after the ball clears the net to the other side.
## A kill additionally needs an observed legal floor contact before reset.
var samples:=8
var trace:=false
var stats:={}
var early_only:=false
func run()->void:
    var flags:=OS.get_cmdline_user_args()
    var numbers:=[3,9]
    if flags.size() and flags[0]!="all":numbers=[int(flags[0])]
    if flags.size()>1:samples=clampi(int(flags[1]),1,8)
    if flags.size()>2:game_seed=int(flags[2])
    trace="trace" in flags
    early_only="early" in flags
    await setup()
    print("seed=",game_seed," samples=",samples," assist=",g.assist.enabled)
    for number in numbers:
        if "trained" in flags:
            for k in [2,5]:train_to(number,k,TRAINED_RANKS[k])
        for lead in [.75] if early_only else [.75,.46,.34,.24]:
            for follow in [false,true]:
                await measure(number,lead,follow)
    for k in stats:print("TOTAL ",k,"  feeds, attacks, contact, returned, kills, own floor, reset, R, jumps: ",stats[k])
    done()

func measure(number:int,lead:float,follow:bool)->void:
    if g.phase!="menu":g.show_menu()
    g.menu_action("shirt"+str(number))
    g.menu_action("mode4")
    g.rng.seed=game_seed
    tap(KEY_ENTER)
    await physics_frame
    check(g.mode=="block" and g.jersey==number,"block setup")
    if "trained" in OS.get_cmdline_user_args():
        check(g.human.jump_level==160 and is_equal_approx(g.human.block_scale,1.5),"selected player upgraded")
    var row:=[0,0,0,0,0,0,0,0,0]
    for trial_index in samples:
        for k in 360:
            if g.phase=="ready":break
            await physics_frame
        check(g.phase=="ready","ready")
        var fired:=false
        var attack:=false
        var touch:=false
        var returned:=false
        var jumped_here:=false
        var actual:=-1.
        var offset:=Vector3.INF
        var gap:=99.
        var apex:=0.
        var rebound:=Vector3.ZERO
        var site:=Vector3.INF
        var part:=-1
        var at_origin:=Vector3.INF
        click()
        for k in 980:
            await physics_frame
            var p=g.human
            var ai=g.cpu
            if g.phase=="dead":break
            if g.phase=="live" and g.active in ai.wall and not p.airborne and p.prep<0.:
                var to:=Air.horizontal(ai.assignments[g.active]-p.position)
                if follow:walk(to)
                if not fired and ai.wall_at-g.clock<=lead:
                    actual=ai.wall_at-g.clock
                    fired=true
                    tap(KEY_R)
            elif follow:walk(Vector3.ZERO)
            if p.blocking and p.airborne:
                jumped_here=true
                apex=maxf(apex,p.position.y)
            if not attack and g.last_kind in ["spike","tip"] and g.last_team==1:
                attack=true
                offset=g.ball.position-p.position
            if attack and not touch and p.blocking:
                for j in 12:gap=minf(gap,g.ball.position.distance_to(p.joints_now[j]))
            if g.last_touch==g.active and g.last_kind=="block":
                if not touch:
                    rebound=g.strike_log[-1].v
                    site=g.strike_log[-1].at
                    part=g.strike_log[-1].part
                    at_origin=p.position
                touch=true
                if g.ball.position.z<-.105:returned=true
        walk(Vector3.ZERO)
        check(g.phase=="dead","rally completed")
        if jumped_here and "trained" in OS.get_cmdline_user_args():
            if trial_index%2==0:check(g.human.jump_power<1.01,"normal net-height ball gets a short jump")
            else:check(g.human.jump_power>3.15,"trained block rises with the high set")
        var grounded:bool=g.last_floor.is_finite()
        var kill:bool=touch and grounded and g.last_touch==g.active and g.last_kind=="block" and g.winner==0 and g.last_floor.z<0. and Air.in_bounds(g.last_floor)
        var own:bool=touch and grounded and g.last_floor.z>0.
        var results:=[true,attack,touch,returned or kill,kill,own,touch and not grounded,fired,jumped_here]
        for j in results.size():row[j]+=int(results[j])
        if trace:print("trial ",trial_index," R ",snapped(actual,.001)," apex ",snapped(apex,.01)," delta ",offset.snapped(Vector3.ONE*.01)," at ",site.snapped(.01*Vector3.ONE)," part ",part," origin ",at_origin.snapped(.01*Vector3.ONE)," net ",g.last_was_net," reflected ",rebound.snapped(Vector3.ONE*.1)," spot ",g.last_floor.snapped(Vector3.ONE*.01)," ",g.outcome)
    await physics_frame
    check(g.block_touches==row[2] and g.block_points==row[4],"counters agree with observed contacts and kills")
    var label:="walk" if follow else "stand"
    if not stats.has(label):stats[label]=[0,0,0,0,0,0,0,0,0]
    for j in row.size():stats[label][j]+=row[j]
    print("BLOCK #",number," lead=",lead," ",label," feeds, attacks, contact, returned, kills, own floor, reset, R, jumps: ",row)

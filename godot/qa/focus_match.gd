extends "res://qa/fixture.gd"
## Real match with delayed input. Use only the controls available to a player.
## Chain a set into the attack, then cover the next ball with another shirt.
var swaps:=0
var last_input:=-1
var follow:=-1
var hit_owner:=-1
var touches:={}
var delegated:={}
var previous_phase:=""
var book_hits:=0
var link_expected:=false
var checked_replay:=false
var last_seen:=-1
var controlled:={}
var showcase:=false
var delay:=.16

func note(what:String)->void:
    print("FRAME ",Engine.get_process_frames()," ",what," #",g.jersey," ",snappedf(g.clock,.01))

func handoff()->void:
    var before:Vector3=g.ball.position
    var speed:Vector3=g.ball.linear_velocity
    var spin:Vector3=g.ball.angular_velocity
    var want:int=g.control.target(g)
    var role:String=g.control.intent(g)
    check(want>=0 and want!=g.active,"handoff available")
    var arc:Vector3=g.tactics.target
    var count:int=g.ball.flight_id
    var last:int=g.active
    var t:float=g.clock
    if swaps%2==0:tap(KEY_X)
    else:click(MOUSE_BUTTON_MIDDLE)
    check(g.active==want and g.human.uid==g.active and not g.athletes[last].human,"exactly requested athlete")
    check(g.ball.position==before and speed==g.ball.linear_velocity and g.ball.angular_velocity==spin and t==g.clock,"live transfer preserves physics")
    check(g.tactics.target==arc and g.ball.flight_id==count,"transfer cannot re-aim a pass")
    check(g.reward_jersey()==12,"opening shirt retains credit")
    delegated[role]=int(delegated.get(role,0))+1
    swaps+=1
    note("SWITCH "+role)

func drive()->void:
    var cpu=g.cpu
    var b=g.tactics
    var flight:int=g.ball.flight_id
    if g.phase=="ready" and g.serving() and g.phase_time>.48:
        click(MOUSE_BUTTON_RIGHT)
        note("SERVE")
    if g.phase!="live":return
    if g.last_touch>=0 and last_seen!=flight:
        last_seen=flight
        if g.player_contact() and g.last_touch<6:
            touches[g.last_kind]=int(touches.get(g.last_kind,0))+1
            controlled[g.athletes[g.last_touch].number()]=true
            note("TOUCH "+g.last_kind+" "+str(snappedf(g.last_speed,.1)))
            if g.last_kind in ["tip","spike"]:
                hit_owner=g.last_touch
                if link_expected:
                    check(g.tactics.completed,"personal set counted even after control transfer")
                    book_hits+=int(g.tactics.completed)
            link_expected=g.last_kind=="set" and g.touches==2
        else:link_expected=false
    var age:float=g.clock-g.last_touch_time
    if age<delay:return
    if cpu.receiver in range(6) and cpu.duty=="set" and b.waiting(g):
        # A real player can take the incoming setter from the pause court,
        # then quick-switch to the called attacker after the ball has left.
        if book_hits==0 and g.active!=cpu.receiver and g.cpu.arrival-g.clock>.46:
            tap(KEY_ESCAPE)
            tap(KEY_0+g.athletes[cpu.receiver].zone)
            check(cpu.receiver==g.active and not g.paused_play,"choose setter by position")
            note("SETTER")
        if g.active==cpu.receiver:
            if last_input!=flight:
                tap(KEY_1)
                click(MOUSE_BUTTON_RIGHT)
                last_input=flight
                note("FLAT set")
        else:
            if b.hitter!=g.active and follow!=flight:
                handoff()
                follow=flight
                return
            if b.hitter==g.active and last_input!=flight and age>delay+.10:
                tap(KEY_E)
                last_input=flight
                note("CALL "+b.NAMES[b.route])
        return
    if cpu.receiver in range(6):
        if cpu.receiver!=g.active and follow!=flight:
            handoff()
            follow=flight
            return
        if last_input==flight or g.active!=cpu.receiver:return
        if follow==flight and age<delay+.075:return
        if cpu.duty=="spike":
            if g.assist.run_style=="":tap(KEY_E)
        elif cpu.duty=="dive":tap(KEY_F)
        elif cpu.duty=="dig":click()
        else:click(MOUSE_BUTTON_RIGHT)
        last_input=flight
        return
    if not cpu.wall.is_empty() and cpu.wall[0]<6 and last_input!=flight:
        if g.active not in cpu.wall and follow!=flight:
            handoff()
            follow=flight
            return
        if g.active in cpu.wall:
            tap(KEY_R)
            last_input=flight

func run()->void:
    await setup()
    var args:=OS.get_cmdline_user_args()
    var seed_id:=714238
    for arg in args:
        if arg.begins_with("seed="):seed_id=arg.trim_prefix("seed=").to_int()
        if arg.begins_with("delay="):delay=arg.trim_prefix("delay=").to_float()
    showcase="movie" in args
    g.rng.seed=seed_id
    g.menu_action("mode0")
    g.menu_action("shirt12")
    var credits:={}
    for n in g.SHIRTS:credits[n]=g.growth.available(n)
    tap(KEY_ENTER)
    await physics_frame
    var shown:=false
    for f in (96000 if g.goal==25 else 36000):
        await physics_frame
        if g.phase=="end":break
        if g.phase!=previous_phase:
            previous_phase=g.phase
            if g.phase=="dead":
                note("SCORE "+str(g.score))
                if hit_owner>=0 and not checked_replay and g.replay_frames.size()>6:
                    var expected:=-1
                    for i in range(g.replay_frames.size()-1,-1,-1):
                        var frame:Dictionary=g.replay_frames[i]
                        if frame.has("strike"):
                            expected=frame.controlled
                            break
                    if expected>=0:
                        var choose:int=6 if g.human.zone!=6 else 3
                        tap(KEY_ESCAPE)
                        tap(KEY_0+choose)
                        var prior:int=g.active
                        tap(KEY_F6)
                        check(g.replaying and g.replay_subject==expected,"replay tracks athlete who struck")
                        for i in (14 if not showcase else 68):await process_frame
                        tap(KEY_F6)
                        check(not g.replaying and g.active==prior and g.human.uid==prior,"replay retains control")
                        checked_replay=true
                hit_owner=-1
            if g.phase=="ready" and g.athletes[1].shirt_id==1 and g.active!=1:
                tap(KEY_ESCAPE)
                tap(KEY_0+g.athletes[1].zone)
                check(g.active==1,"return to setter")
        if showcase and not shown and g.tactics.waiting(g) and g.tactics.team==0 and g.active!=g.cpu.receiver and g.clock-g.last_touch_time>=delay:
            shown=true
            tap(KEY_ESCAPE)
            note("MENU")
            for i in 124:await process_frame
            tap(KEY_0+g.athletes[g.cpu.receiver].zone)
            note("RESUME SETTER")
        drive()
    print("RESULT ",g.score," input changes ",swaps," roles ",delegated," credited ",touches," finish own passes ",book_hits," switched among ",controlled.keys())
    check(g.phase=="end" and maxi(g.score[0],g.score[1])>=g.goal and absi(g.score[0]-g.score[1])>=2,"complete match")
    check(swaps>=3 and controlled.size()>=2,"live multi-role participation")
    check(int(touches.get("spike",0))>=1 and checked_replay,"hit and replay")
    check(book_hits>0,"play at least one own set")
    var bonus:int=2 if g.score[0]>g.score[1] else 1
    for n in g.SHIRTS:check(g.growth.available(n)==credits[n]+(bonus if n==12 else 0),"single credit on "+str(n))
    if showcase:
        for i in 90:await process_frame
    g.show_menu()
    check(g.jersey==12,"lobby selection retained")
    await finish_fixture()

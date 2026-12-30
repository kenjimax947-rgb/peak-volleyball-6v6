extends "res://qa/play.gd"
var images:=false
var snaps:={}
var inputs:={}
var passed_stages:=[]
var turn_started:=false
var intro_checked:=false
var aim_corrected:=false
var freeze_checked:=false
var linked:=false
func still(id:String)->void:
    if not images or snaps.has(id):return
    snaps[id]=true
    await grab("learn-"+id)
func run()->void:
    var flags:=OS.get_cmdline_user_args()
    images="images" in flags
    await setup()
    if images:
        await still("home")
        await ui("spike_lesson" if "quick" in flags else "tutorial")
    else:tap(KEY_F2 if "quick" in flags else KEY_F1)
    check(g.learning,"enter tutorial")
    var t=g.tutorial
    var seen_stage:=-1
    var last:=""
    var count:=0
    var tap_delay:=0
    while g.learning and count<9500:
        await physics_frame
        count+=1
        if t.index!=seen_stage:
            seen_stage=t.index
            check(g.ball.is_visible_in_tree() and g.human.is_visible_in_tree(),"visible court participants")
            last=""
            print("Lesson ",seen_stage+1," ",t.titles[seen_stage]," ",g.phase," ",t.state)
            await still("stage"+str(seen_stage))
        if t.state=="done":
            await still("complete")
            break
        if t.state=="good":
            button(false)
            passed_stages.append(t.index)
            if t.index==0:
                tap(KEY_ESCAPE)
                check(g.paused_play,"pause after success")
                tap(KEY_ESCAPE)
                check(not g.paused_play and t.uses_cursor(),"keep result buttons available")
            if images and t.index==0:
                await still("passed")
                await ui("lesson_next")
            else:tap(KEY_ENTER)
            continue
        if t.state=="retry":
            await still("failed")
            print("FAILED ",t.index," ",t.instruction," ",t.detail," ",g.outcome," ",g.last_floor," ",g.last_kind)
            break
        if t.state=="ready":
            if t.index==6:
                var dest:Vector3=g.approach_target()
                check(dest.is_finite(),"announced approach in lesson")
                var diff:=Air.horizontal(dest-g.human.position)
                if diff.length()>.27:
                    walk(diff)
                else:
                    walk(Vector3.ZERO)
                    if Air.horizontal(g.human.velocity).length()<.3:
                        for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT]:key(k,false)
                        button(true)
            elif t.index==2:button(true)
            else:click()
            continue
        if t.state=="hold":
            if last!=t.hold:
                print(" stop ",t.hold," eta ",snapped(g.cpu.arrival-g.clock,.001)," position ",g.ball.position.snapped(Vector3.ONE*.01))
                last=t.hold
                var pos:Vector3=g.ball.position
                var before:float=g.clock
                for _f in 18:await physics_frame
                check(pos.distance_to(g.ball.position)<.00001 and is_equal_approx(g.clock,before),"a stop holds ball and clock")
                await still(t.hold)
                if t.hold in ["dig","set","jump","hit"]:
                    # Window stretch expands beyond the 16:9 HUD in 4:3
                    # windows and in Godot's square headless display.
                    var centre:Vector2=g.view.camera.unproject_position(g.ball.position)
                    var visible:=Rect2(Vector2.ZERO,g.screen.size).grow(-42.)
                    print("  ball in tutorial viewport ",t.hold," ",centre," size ",g.screen.size," FoV ",g.view.camera.fov," pitch ",snapped(g.view.pitch,.001)," direction ",g.view.camera.to_local(g.ball.position))
                    check(not g.view.camera.is_position_behind(g.ball.position) and visible.has_point(centre),"see ball at "+t.hold)
                match t.hold:
                    "serve":button(false)
                    "set":click(MOUSE_BUTTON_RIGHT)
                    "dig":
                        click(MOUSE_BUTTON_RIGHT)
                        check(t.hold=="dig","wrong button does not fail the lesson")
                        click()
                    "jump":
                        if not freeze_checked:
                            tap(KEY_ESCAPE)
                            check(g.paused_play,"pause mid teaching")
                            tap(KEY_ESCAPE)
                            check(not g.paused_play and t.frozen,"return to paused teaching")
                            freeze_checked=true
                        tap(KEY_SPACE)
                    "hit":
                        motion(45,104)
                        for _f in 10:await physics_frame
                        await still("red")
                        click()
                        check(t.hold=="hit","net forecast warns")
                        aim(-.33,-.132)
                        for _f in 12:await physics_frame
                        await still("yellow")
                        check(g.view.aim_valid,"can bring marker into court")
                        click()
            elif t.hold=="hit" and count%38==0:
                print("aim ",g.view.aim_valid,g.shot_pitch,g.shot_yaw," ",g.view.pointer)
                break
            continue
        if t.index==0:
            var d:=Air.horizontal(t.goal-g.human.position)
            walk(d if d.length()>.22 else Vector3.ZERO)
            if d.length()<.34:
                for k in [KEY_D,KEY_A,KEY_W,KEY_S,KEY_SHIFT]:key(k,false)
        if t.index==1:
            if not turn_started:
                for k in [KEY_D,KEY_A,KEY_W,KEY_S,KEY_SHIFT]:key(k,false)
                turn_started=true
            var rel:Vector3=g.ball.position-g.view.camera.position
            var yaw:=atan2(-rel.x,-rel.z)
            var pitch:=atan2(rel.y,Vector2(rel.x,rel.z).length())
            motion((g.shot_yaw-yaw)*.28/.0028,(g.look_pitch-pitch)*.28/.0028)
        if t.index==6 and g.focus and g.cpu.arrival-g.clock<.196:
            await still("independent")
    print("Progress ",passed_stages," phase ",g.phase," state ",t.state," total ",t.passed," frames ",count)
    check(t.state=="done" and t.passed==(2 if "quick" in flags else 7),"all seven lessons")
    if t.state=="done":
        if images:await ui("lesson_free")
        else:g.menu_action("lesson_free")
        check(g.mode=="spike" and not g.learning and g.phase=="ready" and g.assist.enabled,"continue to practice")
        g.show_menu()
        tap(KEY_F2)
        check(g.learning and t.index==5 and t.state=="ready","direct spike tutorial")
        click()
        for _f in 10:await physics_frame
        tap(KEY_F6)
        check(t.state=="ready" and g.phase=="ready","retry")
        tap(KEY_N)
        tap(KEY_N)
        check(t.state=="done" and t.passed==0,"skips are not passes")
        tap(KEY_ESCAPE)
        check(g.phase=="menu" and not g.learning,"leave tutorial")
        tap(KEY_F3)
        check(g.learning and t.index==3 and t.first_lesson==3,"direct receive tutorial")
        button(true)
        for _tick in 620:
            await physics_frame
            if t.uses_cursor():break
        check(t.state=="good" and g.success_this_point,"hold left through the entire receiving lesson")
        button(false)
        tap(KEY_ESCAPE)
        g.menu_action("back")
        check(g.phase=="menu" and not g.learning,"leave receive tutorial")
        if images:await ui("approach_lesson")
        else:tap(KEY_F4)
        check(g.running_lesson and t.index==6 and t.state=="ready","direct approach lesson")
        button(true)
        tap(KEY_ESCAPE)
        button(false)
        tap(KEY_ESCAPE)
        check(not t.primary_down and t.state=="ready","no stale mouse input after pause")
        key(KEY_J,true)
        tap(KEY_ESCAPE)
        key(KEY_J,false)
        tap(KEY_ESCAPE)
        check(not t.primary_down and t.state=="ready","no stale J input after pause")
        tap(KEY_ESCAPE)
        g.menu_action("back")
        tap(KEY_F1)
        tap(KEY_N)
        tap(KEY_N)
        key(KEY_J,true)
        for _tick in 260:
            await physics_frame
            if t.hold=="serve":break
        check(t.hold=="serve","serve tutorial reaches stop")
        tap(KEY_ESCAPE)
        key(KEY_J,false)
        tap(KEY_ESCAPE)
        check(not t.frozen and not g.holding and t.acted,"serve release during pause")
        tap(KEY_ESCAPE)
        g.menu_action("back")
        check(not g.running_lesson and g.phase=="menu","lesson flags cleared")
    done()

extends RefCounted
## These lessons use the actual ball, character motor, hand sweeps and referee.
## A hold pauses the approach. The next click still needs a physical contact.
const Air=preload("res://air.gd")
const titles=["移动到位","转动视角","蓄力发球","双臂垫球","额前二传","起跳扣球","跑位扣球"]
var index:=0
var passed:=0
var medals:={}
var state:="ready"
var instruction:=""
var key:=""
var detail:=""
var note:=""
var progress:=-1.
var goal:=Vector3(.35,.024,4.34)
var elapsed:=0.
var note_left:=0.
var frozen:=false
var saved_v:=Vector3.ZERO
var saved_w:=Vector3.ZERO
var saved_static:=true
var hold:=""
var steady:=0.
var acted:=false
var jumped:=false
var aimed:=false
var wrong:=""
var launch_x:=0.
var contact_delay:=-1.
var start_angle:=0.
var actual_distance:=.0
var attempts:=0
var primary_down:=false
var hold_delay:=0.
var release_serve_on_resume:=false
var first_lesson:=0

func uses_cursor()->bool:
    return state in ["good","retry","done"]

func can_turn()->bool:
    return index==1 or (index==6 and state!="ready") or (index==5 and jumped)

func start(g,first:int=0)->void:
    if g.replaying:g.end_replay()
    if g.learning:leave(g)
    g.learning=true
    g.ball.visible=true
    for actor in g.athletes:
        actor.model.position.y=.0
        actor.model.set_eyes(false)
        actor.marker.visible=false
    g.third_person=false
    g.assist.clear()
    g.replay_frames.clear()
    g.last_rally.clear()
    g.preview_drag=false
    g.pause_panel=""
    g.hall.set_score(0,0)
    primary_down=false
    medals.clear()
    passed=0
    index=first
    attempts=0
    first_lesson=first
    prepare(g)

func leave(g)->void:
    if not g.learning:return
    unlock(g)
    g.learning=false
    g.running_lesson=false
    if not g.test_run:g.get_window().title="巅峰排球 6V6"
    g.assist.clear()
    g.holding=false
    g.pause_panel=""
    g.paused_play=false
    Engine.time_scale=1.

func prepare(g)->void:
    unlock(g)
    g.paused_play=false
    g.pause_panel=""
    primary_down=false
    hold_delay=0.
    release_serve_on_resume=false
    g.assist.clear()
    var task:String=["spike","spike","learn_serve","learn_pass","set","spike","spike"][index]
    g.running_lesson=index==6
    g.begin(g.jersey,task,1)
    state="ready"
    hold=""
    jumped=false
    aimed=false
    acted=false
    wrong=""
    elapsed=0.
    note=""
    note_left=0.
    progress=-1.
    contact_delay=-1.
    steady=0.
    g.view.reset(g)
    g._consume()
    if not g.test_run:g.get_window().title="巅峰排球 6V6  ·  新手教程  /  "+titles[index]
    if index in [0,1]:
        var spot:=Vector3(-1.86,.002,6.62) if index==0 else Vector3(goal.x,.002,goal.z)
        g.human.reset_at(spot)
        var coach=g.athletes[g.server]
        coach.reset_at(Vector3(2.83,.002,1.55))
        g._carry_ball()
        g.shot_yaw=.0
        state="play"
    if index in [5,6]:
        g.human.reset_at(Vector3(-2.38,.002,1.43) if index==5 else Vector3(-1.38,.002,3.57))
        g.shot_yaw=-.165
        g.shot_pitch=-.127
    g.mouse_idle=.0
    g.look_pitch=-.26 if index==0 else (-.29 if index==6 else .0)
    if index==0:g.shot_yaw=-.29
    g.view.reset(g)
    g.view.yaw=.245 if index==6 else g.shot_yaw
    if index in [3,4,5]:
        var delta:Vector3=g.ball.position-g.human.position-Vector3.UP*1.58
        g.view.yaw=lerp_angle(g.shot_yaw,atan2(-delta.x,-delta.z),.94)
        g.view.pitch=.85*atan2(delta.y,Air.horizontal(delta).length())
    if index==0:g.view.pitch=g.look_pitch
    if index==6:g.view.pitch=g.view.approach_pitch()
    g.view.update(g,.016)
    g._capture_mouse(true)
    start_angle=g.shot_yaw
    match index:
        0:cue("W + D","走到蓝圈里","W 向球网走，S 后退，A 和 D 左右移动。")
        1:cue("鼠标","对准队友手中的球","把屏幕中央的十字移到排球上，稍停一下。")
        2:cue("左键","按住鼠标左键","看蓄力条，等提示变黄再松手。")
        3:cue("左键","按住左键接球","保持按住就能垫球。也可以点一下，停球后再点。")
        4:cue("左键","让队友送一球","球到额前会暂停。到时按右键托球。")
        5:cue("左键","让二传把球托起","只点一下。稍后会停球，等你按空格。")
        6:cue("W + A","跑到四号位","二传会把球传到蓝圈前上方。向左前方助跑。")

func cue(button:String,title:String,copy:String,value:float=-1.)->void:
    key=button
    instruction=title
    detail=copy
    progress=value

func hint(text:String)->void:
    note=text
    note_left=1.35

func lock(g,why:String)->void:
    if frozen:return
    frozen=true
    hold=why
    saved_static=g.ball.freeze
    saved_v=g.ball.linear_velocity
    saved_w=g.ball.angular_velocity
    g.ball.freeze=true
    Engine.time_scale=1.

func unlock(g)->void:
    if not frozen:return
    if not saved_static:
        g.ball.freeze=false
        g.ball.linear_velocity=saved_v
        g.ball.angular_velocity=saved_w
    frozen=false
    hold=""

func stop(g,why:String,button:String,prompt:String,info:String)->void:
    lock(g,why)
    state="hold"
    cue(button,prompt,info)
    note=""
    g.audio.play_cue("click",.62)

func finish(g,ok:bool,title:String,copy:String)->void:
    lock(g,"result")
    state="good" if ok else "retry"
    g.holding=false
    if ok:
        medals[index]=true
        passed=medals.size()
    note=""
    progress=-1.
    g._capture_mouse(false)
    g.audio.play_cue("click" if ok else "net",.72)
    cue("",title,copy)
    g.screen.queue_redraw()

func advance(g)->void:
    if index==6:
        lock(g,"result")
        state="done"
        g._capture_mouse(false)
        if passed==7:
            g.completed_training=true
            g._save()
        return
    index+=1
    attempts=0
    prepare(g)

func retry(g)->void:
    attempts+=1
    prepare(g)

func action(g,value:String)->void:
    if state=="ready":
        if value!="main":
            hint("先按左键开始")
            return
        if index==2:
            g.command("main")
            cue("左键","继续按住","蓄力过半后松开左键。",.0)
        elif index==6:
            if Air.horizontal(g.approach_target()-g.human.position).length()>.39:
                hint("先跑向蓝圈，再要球")
                return
            g.look_pitch=.0
            note=""
            g.assist.press(g,"main")
            cue("左键","准备进攻","按住左键，观察四号位的来球。" if g.assist.enabled else "看准来球，按空格起跳，再按左键挥臂。")
        else:
            g.command("main")
            cue("观察","看清来球","先看球，等动作提示变黄。")
        state="play"
        return
    if state=="hold":
        if hold=="serve":
            hint("松开鼠标左键")
            return
        var expected:String={"dig":"main","set":"alt","jump":"jump","hit":"main"}.get(hold,"")
        if value!=expected:
            hint("这一步请按"+key)
            return
        if hold=="hit" and not g.view.aim_valid:
            hint("先把红圈调成黄圈")
            return
        var act:=hold
        unlock(g)
        state="play"
        note=""
        if act=="jump":
            jumped=g.command("jump")
            cue("观察","跟着球上升","手臂扬起后，会再次暂停让你瞄准。")
        else:
            acted=g.command(value)
            cue("观察","看球飞向哪里","手碰到球的瞬间才会改变球速。")
        return
    if state=="play" and index==6:
        if g.assist.enabled:g.assist.press(g,value)
        elif g.command(value):
            if value=="jump":jumped=true
            if value in ["main","alt"]:acted=true
        return
    if state=="play" and index>=3 and not acted:hint("先等黄色提示")

func pause_input(g)->void:
    primary_down=false
    hold_delay=.0
    release_serve_on_resume=index==2 and g.phase=="toss" and g.holding

func continue_input(g)->void:
    if hold=="dig":cue("左键","现在垫球","提前伸出双臂，在腰前把球垫起。")
    if release_serve_on_resume:
        release_serve_on_resume=false
        if hold=="serve":
            unlock(g)
            state="play"
        g.release()
        acted=true
        cue("观察","球已发出","留意发球的弧线和落点。")

func release_primary(g)->void:
    primary_down=false
    if hold=="serve":
        unlock(g)
        state="play"
    if index==2 and g.phase=="toss":
        acted=true
        cue("观察","球已发出","留意发球的弧线和落点。")
    g.release()
    g.assist.release()

func handle(g,ev:InputEvent)->bool:
    if g.paused_play:return false
    if (ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT) or (ev is InputEventKey and ev.keycode==KEY_J):
        primary_down=ev.pressed
    if ev is InputEventMouseMotion and (ev.relative.length()>320. or ev.screen_relative.length()>320.) and elapsed<.13:return true
    if ev is InputEventKey and ev.pressed and not ev.echo:
        var k:Key=ev.keycode
        if k in [KEY_F11,KEY_M]:return false
        if k==KEY_ESCAPE:
            if state=="done":g.show_menu()
            else:g.pause_now()
            return true
        if k==KEY_N and state!="done":
            advance(g)
            return true
        if k==g.bindings.codes.replay and state!="done":
            retry(g)
            return true
        if k==KEY_ENTER or k==KEY_KP_ENTER:
            if state=="good":advance(g)
            elif state=="retry":retry(g)
            elif state=="done":g.menu_action("lesson_match")
            elif state=="ready" and index!=2:action(g,"main")
            return true
        if uses_cursor():return true
        if k==KEY_SPACE:action(g,"jump")
        if k==KEY_J:action(g,"main")
        if k==KEY_H and index==6:
            g.menu_action("assist")
            retry(g)
        return true
    if ev is InputEventMouseMotion:
        if uses_cursor():
            g.screen.update_cursor(ev.position)
            return true
        if not can_turn():return true
        if ev.relative.length()>.1:aimed=true
        return false
    if ev is InputEventMouseButton or ev is InputEventKey:
        var mouse:bool=ev is InputEventMouseButton
        var primary:bool=(ev.button_index==MOUSE_BUTTON_LEFT if mouse else ev.keycode==KEY_J)
        if not ev.pressed and primary:
            release_primary(g)
        if mouse and ev.pressed:
            if uses_cursor():
                if primary:g.menu_action(g.screen.hit(ev.position))
            elif primary:action(g,"main")
            elif ev.button_index==MOUSE_BUTTON_RIGHT:action(g,"alt")
        return true
    return true

func render_step(g,dt:float)->void:
    elapsed+=dt
    note_left=maxf(.0,note_left-dt)
    if note_left<=0.:note=""
    if index==0 and state=="play":
        g.view.foot_mark.visible=true
        g.view.foot_mark.position=goal
        g.view.foot_mark.scale=Vector3.ONE*1.25
        g.view.foot_mark.rotation.y=elapsed
    if hold=="dig" and primary_down:
        hold_delay+=dt
        cue("左键","保持按住，准备垫球","球到身前，双臂会自动并拢。",minf(1.,hold_delay/.75))
        if hold_delay>=.75:action(g,"main")
    elif hold=="hit":
        if not g.view.aim_valid:
            var low:bool=g.view.aim_note=="注意过网高度"
            cue("鼠标","向上推一点" if low else "把红圈移回场内","抬高角度，让球越过球网。" if low else "左右调整方向，向下拉让球落得近一些。")
        elif not aimed:
            note=""
            cue("鼠标","移动黄色落点圈","左右调方向，上推打远，下拉打近。")
        else:
            note=""
            cue("左键","现在挥臂扣球","黄圈是预估落点，点左键让手掌击球。")

func tick(g,dt:float)->float:
    if frozen:return 1.
    var p=g.human
    if index==0:
        var d:=Air.horizontal(goal-p.position)
        var direction:=""
        if absf(d.z)>.23:direction="W" if d.z<0. else "S"
        if absf(d.x)>.23:direction+=(" + " if direction!="" else "")+("D" if d.x>0. else "A")
        if d.length()<=.38:
            steady+=dt
            cue("松开","在这里停下","接球前先站稳，手臂会更容易对准球。",minf(1.,steady/.17))
            if steady>.15 and Air.horizontal(p.velocity).length()<1.25:
                finish(g,true,"站位准确","比赛里看蓝圈找位置。W 永远朝球网移动。")
        else:
            steady=0.
            cue(direction,"走到蓝圈里","W 向球网走，S 后退，A 和 D 左右移动。",clampf(1.-d.length()/3.2,.0,1.))
        return 1.
    if index==1:
        var cam:Camera3D=g.view.camera
        var offset:Vector2=g.screen._world(g.ball.position)-Vector2(800,450)
        var locked:bool=not cam.is_position_behind(g.ball.position) and offset.length()<38.
        if locked:
            steady+=dt
            cue("鼠标","保持准星对准球","稳住视角，观察球在队友手中的位置。",minf(1.,steady/.22))
            if steady>.21:finish(g,true,"已经找到了球","比赛会自动跟球。按 G 可切换成手动视角。")
        else:
            steady=0.
            var turn:="右" if offset.x>0. else "左"
            if absf(offset.y)>absf(offset.x) and not cam.is_position_behind(g.ball.position):
                turn="下" if offset.y>0. else "上"
            cue("鼠标","向"+turn+"移动鼠标","让中央十字进入排球外的黄圈。")
        return 1.
    if g.phase=="dead":
        outcome(g)
        return 1.
    if state=="ready":
        if index==6:
            var diff:=Air.horizontal(g.approach_target()-p.position)
            var near:bool=diff.length()<=.32
            if not near:
                var direction:String=g.screen.route_hud._keys(Vector2(diff.x,diff.z))
                cue(direction,"跑到四号位","二传会把球传到蓝圈前上方。按方向键跑过去。",clampf(1.-diff.length()/3.05,.0,1.))
            else:
                cue("左键","站稳，按住左键" if g.assist.enabled else "站稳，左键要球","起跳后微调黄圈方向，保持按住直到扣球。" if g.assist.enabled else "等二传出球后按空格起跳，左键挥臂。")
                if primary_down and g.assist.enabled and Air.horizontal(p.velocity).length()<1.22:action(g,"main")
        return 1.
    if index==2:
        if g.phase=="toss" and g.holding:
            cue("左键","继续按住","蓄力过半后松开左键。",g.charge)
            if g.charge>=.643:
                stop(g,"serve","松开","松开鼠标左键","现在力度合适。松手后手臂会向前挥出。")
                return 1.
            return .49
        return .8
    var eta:float=g.cpu.arrival-g.clock
    var closing:float=clampf(1.-eta/1.16,.0,1.)
    if index in [3,4]:
        if g.success_this_point:
            if contact_delay<0.:contact_delay=.4
            contact_delay-=dt
            if contact_delay<=.0:
                if index==3:finish(g,true,"垫球成功","实战可提前按住左键。近球自动补位，远球追蓝圈。")
                else:finish(g,true,"二传到位","球到额头前上方时，双手向上托球。")
            return .86
        if not acted:
            if index==3 and primary_down:cue("左键","继续按住","看着来球，先站稳，准备并拢手臂。",closing)
            else:cue("观察","看着来球下落" if index==3 else "等球到额前","等提示变黄，再按键。",closing)
            if eta<=(.115 if index==3 else .122):
                if index==3:stop(g,"dig","左键","现在垫球","提前伸出双臂，在腰前把球垫起。")
                else:stop(g,"set","右键","现在托球","球正落到额前。按鼠标右键二传。")
                return 1.
        return .55 if eta<.5 else .83
    if index==5:
        if not jumped:
            cue("观察","准备起跳","还不用挥臂。等二传把球托到你面前。",closing)
            if eta<=.47:
                stop(g,"jump","空格","现在起跳","按空格离地，先不要点左键。")
                return 1.
        elif not acted:
            if eta<=.137:
                aimed=false
                stop(g,"hit","鼠标","选择落点","移动黄圈瞄准，再按左键挥臂。")
                return 1.
            cue("观察","向上起跳","留意头顶的球和对面场上的黄色落点。",closing)
        else:cue("观察","挥臂扣球","看球从什么高度越过网带。")
        if g.airborne_hits>0:return 1.
        if acted and p.action in ["spike","tip"]:
            return lerpf(1.,.34,smoothstep(.018,.131,-p.swing))
        return .34 if jumped else .73
    if g.airborne_hits>0:
        cue("观察","看球的落点","球能否过网，取决于高度、角度和力量。")
        return 1.
    if g.assist.enabled:
        if g.assist.needs_run and not p.airborne and p.prep<0.:
            cue("移动","回到蓝圈","球已经离开二传的手，追上它再起跳。")
        elif g.assist.strike!="":
            if g.focus:cue("鼠标","看黄圈，微调方向","已经准备挥臂。保持不动也能完成这球。",closing)
            else:cue("左键","已准备好动作","保持站稳，球到合适高度就会起跳。",closing)
        else:cue("左键","现在准备扣球","马上按左键，辅助会帮你衔接动作。",closing)
    else:
        if not p.airborne and p.prep<0.:
            cue("空格","现在起跳" if eta<.57 else "准备起跳","起跳后，用鼠标调整角度。",clampf(1.-(eta-.47),.0,1.))
        elif p.action=="":
            cue("左键","现在挥臂" if eta<.195 else "准备挥臂","球到手掌之前就要按下左键。",closing)
    if g.focus and p.action in ["spike","tip"]:
        return lerpf(1.,g.motion_rate,smoothstep(.018,.131,-p.swing))
    return g.motion_rate if g.focus else (.52 if eta<.77 else 1.)

func outcome(g)->void:
    if index==2 and g.winner==0 and g.last_kind=="serve":
        finish(g,true,"发球过网","发球时按住蓄力，松开确定力度。")
        return
    if index>=5 and g.airborne_hits>0 and g.success_this_point:
        finish(g,true,"成功扣进场内","这次球速约 %d 公里/小时。%s"%[roundi(g.last_speed),"接下来跑到四号位再扣。" if index==5 else "你可以上场了。"])
        return
    if index==2:
        finish(g,false,"发球没能落在界内","按住左键不放，看到黄色松手提示再松开。")
    elif index in [3,4]:
        finish(g,false,"来球没接起来","等画面停下，再按提示做动作。")
    elif g.airborne_hits==0:
        if not g.approaches:finish(g,false,"没能起跳","按住左键等待起跳。" if g.assist.enabled and index==6 else "先按空格跳起来，再按左键扣球。")
        elif g.missed_swings:finish(g,false,"手掌没碰到球","站稳再要球，等球落到头顶前方再挥臂。")
        else:finish(g,false,"挥臂晚了","可以在球还没到手掌时就按下左键。")
    elif g.last_was_net:finish(g,false,"球碰到了网带","鼠标向上推一点，提高出手角度。")
    elif g.outcome=="出界":finish(g,false,"这球出界了","把黄圈往场内移。向下轻拉可缩短距离。")
    else:finish(g,false,"球没能过网","试着让黄圈对准球网后方的空地。")

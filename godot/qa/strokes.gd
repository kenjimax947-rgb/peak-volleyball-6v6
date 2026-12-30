extends "res://qa/play.gd"
## Same pass, different footwork. InputEvents drive the retail match and
## replay paths. The optional caption and cut times are only for recording.
const CASES=[
    ["main",0.,0.,.0,"高点扣球"],
    ["main",-.242,0.,.0,"向右侧伸展"],
    ["main",.238,.0,.0,"转体追球"],
    ["main",0.,.188,.0,"前探扣球"],
    ["main",0.,-.205,.0,"跑得过近，收肘"],
    ["power",0.,.0,.0,"转髋重扣"],
    ["cut",0.,.0,-.181,"切腕斜线"],
    ["tip",0.,0.,.0,"单手轻吊"],
    ["main",1.15,0.,.0,"跑过头"]
]
var caption:Label
var record:=false
var target:=Vector3.INF
func title_card()->void:
    var layer:=CanvasLayer.new()
    root.add_child(layer)
    layer.layer=12
    caption=Label.new()
    layer.add_child(caption)
    caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
    caption.add_theme_font_override("font",g.screen.bold)
    caption.add_theme_font_size_override("font_size",26)
    caption.add_theme_color_override("font_color",Color("f7fbff"))
    var box:=StyleBoxFlat.new()
    box.bg_color=Color("041b36ed")
    box.border_color=Color("36e6ee")
    box.border_width_left=5
    box.set_corner_radius_all(6)
    caption.add_theme_stylebox_override("normal",box)
    caption.position=Vector2(64,735)
    caption.size=Vector2(548,70)
    caption.hide()
func steer(goal:Vector3)->void:
    var v:=Air.horizontal(g.human.velocity)
    var r:=Air.horizontal(goal-g.human.position)-v*v.length()/82.
    key(KEY_A,r.x<-.018)
    key(KEY_D,r.x>.018)
    key(KEY_W,r.z<-.018)
    key(KEY_S,r.z>.018)

func marker(stage:String,k:int)->void:
    if record:print("TAKE ",k," ",stage," ",Engine.get_frames_drawn())

func run()->void:
    await setup()
    record="movie" in OS.get_cmdline_user_args()
    if record:title_card()
    for k in CASES.size():
        var spec:Array=CASES[k]
        if g.phase!="menu":g.show_menu()
        g.menu_action("assist2")
        g.menu_action("shirt9")
        g.menu_action("mode1")
        g.rng.seed=25135
        tap(KEY_ENTER)
        for i in 4:await physics_frame
        var lane:Vector3=g.approach_target()
        var goal_pos:=lane+Vector3(spec[1],0.,spec[2])
        marker("start",k)
        click()
        var jumped:=false
        var fired:=false
        var was_aimed:=false
        var diff:=Vector3.ZERO
        var release:Vector3=g.cpu.predicted
        if k==0:target=release
        check(release.distance_to(target)<.004,"unchanged setter destination")
        for i in 740:
            await physics_frame
            if g.phase=="dead":break
            if g.phase!="live" or fired:continue
            var eta:float=g.cpu.arrival-g.clock
            if not jumped:
                steer(goal_pos)
                if eta<=.47:
                    for key_code in [KEY_A,KEY_D,KEY_S,KEY_W]:key(key_code,false)
                    diff=Air.horizontal(g.human.position-lane)
                    tap(KEY_SPACE)
                    jumped=true
            if jumped and g.human.airborne and not was_aimed and eta<=.32:
                aim(spec[3],-.155)
                was_aimed=true
            if eta<=(.117 if spec[0]=="tip" else .136):
                fired=true
                match spec[0]:
                    "power":tap(KEY_E)
                    "cut":tap(KEY_Q)
                    "tip":click(MOUSE_BUTTON_RIGHT)
                    _:click()
        check(g.phase=="dead" and jumped and fired,"real rally finishes")
        check((g.airborne_hits>0)==(k!=CASES.size()-1),"only the long miss stays untouched")
        var speed:float=g.strike_log[0].v.length() if g.airborne_hits else .0
        var tech:String=g.human.attack.take
        print("Demo ",k," ",tech," delta ",diff.snapped(Vector3.ONE*.01)," set ",release," speed ",snapped(speed,.01)," ",g.outcome)
        marker("end",k)
        for i in 34:await physics_frame
        var here:Vector3=g.human.position
        var ball_at:Vector3=g.ball.position
        var snapshot=g.score.duplicate()
        tap(KEY_F6)
        check(is_finite(g.replay_impact)==(g.airborne_hits>0),"record actual touch or silent miss")
        var opened:=false
        var dur:=.0
        for i in 600:
            # Inspect after _process, before the next live physics tick.
            # Fast spikes can reach the end of the recording in close-up.
            await create_timer(.0).timeout
            if not g.replaying:break
            if not opened and g.replay_close:
                opened=true
                if record:
                    var timing:String="到位" if diff.length()<.065 else "偏差 %d cm"%roundi(diff.length()*100.)
                    if diff.length()>1.:timing="偏差 %.2f m"%diff.length()
                    var result:String="%d km/h"%roundi(speed*3.6) if speed>.0 else "挥空"
                    caption.text="%02d    %s    /    %s    ·    %s"%[k+1,timing,spec[4],result]
                    caption.show()
                marker("close",k)
            if g.replay_close:dur+=1./60.
            if opened and not g.replay_close:break
        if record:caption.hide()
        marker("back",k)
        if g.replaying:tap(KEY_F6)
        print("    replay ",g.replay_label," ",snapped(dur,.01))
        check(opened and not g.replaying,"close up actually shown")
        if g.ball.position.distance_to(ball_at)>=.0001 or here.distance_to(g.human.position)>=.0001:
            print("    restore offset: player ",g.human.position-here," ball ",g.ball.position-ball_at," phase ",g.phase," clock ",g.clock," duration ",g.replay_duration," cursor ",g.replay_time)
        check(snapshot==g.score and g.ball.position.distance_to(ball_at)<.0001 and here.distance_to(g.human.position)<.0001,"replay restored live world")
    done()

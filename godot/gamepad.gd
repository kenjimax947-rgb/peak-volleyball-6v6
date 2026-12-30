extends RefCounted
## Logical Godot joypad events. No synthetic keyboard input: custom keyboard
## bindings and pad controls are independent, even inside the lessons.
const BUTTONS={
    JOY_BUTTON_A:"main", JOY_BUTTON_B:"alt", JOY_BUTTON_X:"dive", JOY_BUTTON_Y:"block",
    JOY_BUTTON_LEFT_SHOULDER:"jump", JOY_BUTTON_RIGHT_SHOULDER:"cut",
    JOY_BUTTON_LEFT_STICK:"call", JOY_BUTTON_RIGHT_STICK:"view",
    JOY_BUTTON_DPAD_UP:"assist", JOY_BUTTON_DPAD_DOWN:"look",
    JOY_BUTTON_BACK:"replay", JOY_BUTTON_START:"pause"
}
const LABELS={"main":"A","alt":"B","dive":"X","block":"Y","jump":"LB","cut":"RB",
    "power":"RT","sprint":"LT","call":"LS","view":"RS","replay":"Back","pause":"Start",
    "assist":"↑","look":"↓","switch":"LT+→"}
const DIRECTIONS={JOY_BUTTON_DPAD_UP:Vector2.UP,JOY_BUTTON_DPAD_DOWN:Vector2.DOWN,
    JOY_BUTTON_DPAD_LEFT:Vector2.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2.RIGHT}
const ZONES=[.12,.20,.30]
const SPEEDS=[1.65,2.55,3.75]
var menu=preload("res://pad_menu.gd").new()
var device:=-1
var active:=false
var unplugged:=false
var sensitivity:=1
var deadzone:=1
var vibration:=true
var left:=Vector2.ZERO
var right:=Vector2.ZERO
var sprint:=false
var power:=false
var held:={}
var serve_button:=-1

func connected()->bool:
    return not Input.get_connected_joypads().is_empty()

func label(action:String)->String:
    return LABELS.get(action,action)

func hint(text:String)->String:
    if not active:return text
    # Translate only keyboard directions, before inserting the A face label.
    if text=="W 向球网走，S 后退，A 和 D 左右移动。":return "左摇杆上推靠近球网，下拉后退，左右推横移。"
    var lead:=text.get_slice("    ",0)
    if lead in ["W","S","A","D","W + A","W + D","S + A","S + D"]:
        var arrow:=lead.replace(" + ","").replace("W","↑").replace("S","↓").replace("A","←").replace("D","→")
        return "左摇杆 "+arrow+text.substr(lead.length())
    text=text.replace("数字 / 滚轮","滚轮").replace("数字或滚轮","滚轮").replace("滚轮","十字键 ← →")
    return text.replace("鼠标左键","A").replace("鼠标右键","B").replace("左键","A").replace("右键","B") \
        .replace("鼠标","右摇杆").replace("空格","LB").replace("Shift","LT").replace("WASD","左摇杆") \
        .replace("方向键","左摇杆").replace("W 永远","左摇杆上推永远").replace("按 H","按 ↑").replace("按 G","按 ↓")

func restore(cfg:ConfigFile)->void:
    var speed=cfg.get_value("pad","sensitivity",1)
    var zone=cfg.get_value("pad","deadzone",1)
    sensitivity=speed if typeof(speed)==TYPE_INT and speed in [0,1,2] else 1
    deadzone=zone if typeof(zone)==TYPE_INT and zone in [0,1,2] else 1
    var enabled=cfg.get_value("pad","vibration",true)
    vibration=enabled if typeof(enabled)==TYPE_BOOL else true

func save_into(cfg:ConfigFile)->void:
    cfg.set_value("pad","sensitivity",sensitivity)
    cfg.set_value("pad","deadzone",deadzone)
    cfg.set_value("pad","vibration",vibration)

func rumble(g,strength:float)->void:
    if not active or not vibration or g.test_run or device<0:return
    Input.start_joy_vibration(device,.20+.48*strength,.12+.67*strength,.055+.065*strength)

func stop()->void:
    if device>=0 and device in Input.get_connected_joypads():
        Input.stop_joy_vibration(device)

func reset()->void:
    stop()
    left=Vector2.ZERO
    right=Vector2.ZERO
    sprint=false
    power=false
    serve_button=-1
    held.clear()
    menu.reset()
    menu.focus=""

func connection(g,id:int,joined:bool)->void:
    if joined:
        if device<0 and g.phase=="menu":
            device=id
            active=true
    elif id==device:
        var playing:bool=g.phase not in ["menu","end"] and not g.paused_play
        var in_use:bool=active or busy()
        reset()
        device=-1
        active=false
        if playing and in_use and not (g.learning and g.tutorial.uses_cursor()):
            g.pause_now()
            unplugged=true
        g.screen.selected=""
    g.screen.queue_redraw()

func keyboard(g,event:InputEvent)->void:
    if not active:return
    if (event is InputEventKey and event.pressed and not event.echo) or \
        (event is InputEventMouseButton and event.pressed) or event is InputEventScreenTouch or \
        (event is InputEventMouseMotion and event.relative.length_squared()>2.25):
        active=false
        menu.reset()
        menu.focus=""
        g.screen.selected=""
        g.screen.queue_redraw()

func draw_focus(screen)->void:
    menu.draw(screen,active)

func _stick(raw:Vector2)->Vector2:
    var length:=raw.length()
    var zone:float=ZONES[deadzone]
    if length<=zone:return Vector2.ZERO
    return raw/length*minf(1.,(length-zone)/(1.-zone))

func movement()->Vector2:
    return _stick(left)

static func trigger_down(value:float,previous:bool)->bool:
    return value>(.29 if previous else .40)

func turn_delta(g,raw:Vector2,dt:float)->Vector2:
    var axis:=_stick(raw)
    var precision:bool=g.focus or g.human.airborne or g.serving()
    var scale:float=SPEEDS[sensitivity]*dt*(.46 if precision else 1.)
    return axis*lerpf(.28,1.,axis.length())*scale

func busy()->bool:
    return not held.is_empty() or power or sprint or movement()!=Vector2.ZERO or _stick(right)!=Vector2.ZERO

func _steer(g,dt:float)->void:
    var direction:=Vector2.ZERO
    for key in DIRECTIONS:
        if held.has(key):direction+=DIRECTIONS[key]
    menu.steer(g,direction if direction!=Vector2.ZERO else movement(),dt)

func update(g,dt:float)->void:
    if not active:return
    var axis:=_stick(right)
    var panel:String=menu.context(g)
    if panel!="":
        _steer(g,dt)
        if panel in ["lobby","upgrade","locker"]:g.portrait_yaw+=axis.x*dt*3.4
        return
    if g.paused_play or g.replaying or g.phase in ["menu","end","dead"] or axis==Vector2.ZERO:return
    if g.learning:
        if not g.tutorial.can_turn():return
        g.tutorial.aimed=true
    # Angular rate per real second. A shallow tilt gives fine wrist control
    # even in slow motion; full deflection still turns quickly on the floor.
    g.turn_aim(turn_delta(g,right,dt))

func _activate(g,id:int)->void:
    if device!=id:
        reset()
        device=id
    unplugged=false
    if not active:
        active=true
        g.preview_drag=false
        g.screen.selected=""
        g.screen.queue_redraw()

func handle(g,ev:InputEvent)->void:
    if not g.test_run and not g.get_window().has_focus():return
    if ev is InputEventJoypadMotion:
        var axis:int=ev.axis
        var value:float=ev.axis_value
        if axis<JOY_AXIS_LEFT_X or axis>JOY_AXIS_TRIGGER_RIGHT:return
        var trigger:=axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]
        if (value>.40 if trigger else absf(value)>ZONES[deadzone]):
            if device!=ev.device and busy():return
            _activate(g,ev.device)
        if device!=ev.device:return
        match axis:
            JOY_AXIS_LEFT_X:left.x=value
            JOY_AXIS_LEFT_Y:left.y=value
            JOY_AXIS_RIGHT_X:right.x=value
            JOY_AXIS_RIGHT_Y:right.y=value
            JOY_AXIS_TRIGGER_LEFT:sprint=trigger_down(value,sprint)
            JOY_AXIS_TRIGGER_RIGHT:
                # One strike per squeeze, including analog trigger jitter.
                var down:=trigger_down(value,power)
                if down==power:return
                power=down
                _action(g,"power",down,JOY_BUTTON_MAX)
        if active and axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and menu.context(g)!="":_steer(g,.0)
        return
    var button:int=ev.button_index
    if ev.pressed:
        if button not in BUTTONS and button not in DIRECTIONS:return
        if device!=ev.device and busy():return
        _activate(g,ev.device)
        if held.has(button):return
        held[button]=true
    else:
        if device!=ev.device or not held.has(button):return
        held.erase(button)
    if button in DIRECTIONS and menu.context(g)!="":
        _steer(g,.0)
        return
    _action(g,BUTTONS.get(button,""),ev.pressed,button)

func _action(g,action:String,down:bool,button:int)->void:
    if not down:
        if action=="main":
            if g.learning and not g.paused_play:g.tutorial.release_primary(g)
            else:g.assist.release(g,"pad")
        if serve_button==button:
            serve_button=-1
            g.release()
        return
    if menu.context(g)!="":
        menu.press(g,button)
        return
    if g.replaying:
        if action in ["pause","replay","alt"]:g.end_replay()
        elif action=="main":g.replay_paused=not g.replay_paused
        elif action=="dive":g.cycle_replay_view()
        elif button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
            g.replay_step(1 if button==JOY_BUTTON_DPAD_RIGHT else -1)
        return
    if action=="pause":
        g.pause_now()
        return
    if g.learning:
        var t=g.tutorial
        match action:
            "replay":t.retry(g)
            "block":t.advance(g)
            "assist":
                if t.index==6:
                    g.menu_action("assist")
                    t.retry(g)
            "main","alt","jump":
                if action=="main":t.primary_down=true
                t.action(g,action)
        return
    if action=="replay":
        g.start_replay()
        return
    # Menus and replays own the D-pad first. One fresh press changes one
    # play, and the same eligibility and release rules apply as on the wheel.
    if button==JOY_BUTTON_DPAD_RIGHT and sprint and g.mode=="match":
        g.player_action("switch")
        return
    if button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
        if g.plan.wheel(g,1 if button==JOY_BUTTON_DPAD_RIGHT else -1):return
        if g.tactics.can_select(g):
            g.tactics.choose(g,g.tactics.selected+(1 if button==JOY_BUTTON_DPAD_RIGHT else -1))
        return
    if action=="":
        return
    var was_holding:bool=g.holding
    g.player_action(action,"pad")
    if not was_holding and g.holding:
        g.charge_source=""
        serve_button=button

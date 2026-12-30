extends RefCounted
## The real LineEdit owns OS input methods, selection, paste and backspace.
## Text is painted in court UI coordinates to match the other controls.
const Pad=preload("res://gamepad.gd")
var field:LineEdit
var stick:=Vector2.ZERO
var look:=Vector2.ZERO
var sprint:=false
var trigger:=false
var serve_source:=""
var serve_rally:=-1
var _before:=""

func setup(g)->void:
    if is_instance_valid(field):return
    field=LineEdit.new()
    field.name="RoomEditor"
    field.size=Vector2(190,28)
    field.modulate.a=.0
    field.mouse_filter=Control.MOUSE_FILTER_IGNORE
    field.context_menu_enabled=false
    field.visible=false
    g.screen.add_child(field)
    field.text_changed.connect(_changed.bind(g))

func reset()->void:
    stick=Vector2.ZERO
    look=Vector2.ZERO
    trigger=false
    serve_source=""
    serve_rally=-1
    sprint=false

func _changed(value:String,g)->void:
    var n=g.online
    var text:=""
    match n.focus:
        "nickname":
            text=value.left(10)
            n.nickname=text
        "address":
            for c in value.to_lower():
                if c in "0123456789.:localhost":text+=c
            n.address=text
        "code":
            for c in value.to_upper():
                if c in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ- ":text+=c
                if text.length()==32:break
            n.code=text
        "pin","level_0","level_1":
            for c in value:
                if c in "0123456789":text+=c
            if n.focus=="pin":n.pin=text
            else:n.level_text=text
        _:return
    if text!=value:
        field.text=text
        field.caret_column=text.length()

func edit(n,key:String)->void:
    if key==n.focus:
        field.grab_focus()
        field.select_all()
        return
    release_field(n,true)
    n.focus=key
    if key.begins_with("level_"):
        n.level_text=str(n.levels[key.substr(6).to_int()])
        _before=n.level_text
    else:_before=n.get(key)
    field.text=""
    field.max_length={"pin":4,"nickname":10,"address":32,"code":32}.get(key,5)
    field.text=_before
    var s=n.g.screen
    var box:Rect2=s.hitboxes.get(key,Rect2(280,300,210,45))
    field.position=s.origin+(box.position+Vector2(12,4))*s.unit
    field.visible=true
    field.grab_focus()
    field.edit()
    field.caret_column=field.text.length()
    field.select_all()

func release_field(n,commit:=false)->void:
    var key:String=n.focus
    if not is_instance_valid(field) or key=="":return
    if commit:_changed(field.text,n.g)
    field.release_focus()
    field.visible=false
    n.focus=""
    if key.begins_with("level_"):
        if commit and n.level_text!="":n.apply_level(key.substr(6).to_int(),int(n.level_text))
        n.level_text=""
    elif not commit:n.set(key,_before)

func movement(n)->Vector3:
    var d:Vector3=n.g.manual_dir if n.g.test_controls else n.g.bindings.movement()
    if d==Vector3.ZERO and n.g.pad.active:
        var axis:Vector2=n.g.pad._stick(stick)
        d=Vector3(axis.x,0,axis.y)
    return d.limit_length(1.)

func sprinting()->bool:return sprint or Input.is_physical_key_pressed(KEY_SHIFT)

func _turn(n,angle:Vector2)->void:
    n.g.turn_aim(angle)
    n.aim_revision+=1

func tick(n,dt:float)->void:
    if n.menu or not n.g.pad.active or look==Vector2.ZERO:return
    var delta:Vector2=n.g.pad.turn_delta(n.g,look,dt)
    if not delta.is_zero_approx():_turn(n,delta)

func _press(n,act:String,source:String)->void:
    # The authoritative court ignores tosses during its opening countdown.
    # A discarded press must not own the next legal charge.
    if act in ["main","jump","power"] and n.countdown>.0:return
    # Reliable input can arrive before the first mirrored toss frame.
    # Reserve the original source until its matching release, even at high ping.
    if act in ["main","jump","power"] and n.g.serving() and n.g.phase=="ready":
        if serve_source=="" or serve_rally!=n.mirror.rally:
            serve_source=source
            serve_rally=n.mirror.rally
    n.action(act)

func _lift(n,source:String,primary:bool=false)->void:
    if serve_rally==n.mirror.rally and serve_source!="":
        if serve_source!=source and n.g.serving():return
        if serve_source==source:
            serve_source=""
            if n.g.serving() or primary:n.action("release")
            return
    if primary and not n.g.serving():n.action("release")

func _pad(n,ev)->void:
    if ev is InputEventJoypadMotion:
        if n.page!="play" or n.menu:return
        if ev.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
            if ev.axis_value>.40:n.g.pad._activate(n.g,ev.device)
        elif absf(ev.axis_value)>Pad.ZONES[n.g.pad.deadzone]:n.g.pad._activate(n.g,ev.device)
        if n.g.pad.device!=ev.device:return
        match ev.axis:
            JOY_AXIS_LEFT_X:stick.x=ev.axis_value
            JOY_AXIS_LEFT_Y:stick.y=ev.axis_value
            JOY_AXIS_RIGHT_X:look.x=ev.axis_value
            JOY_AXIS_RIGHT_Y:look.y=ev.axis_value
            JOY_AXIS_TRIGGER_LEFT:sprint=Pad.trigger_down(ev.axis_value,sprint)
            JOY_AXIS_TRIGGER_RIGHT:
                var down:=Pad.trigger_down(ev.axis_value,trigger)
                if trigger!=down:
                    trigger=down
                    if down:_press(n,"power","RT")
                    else:_lift(n,"RT")
        return
    var b:int=ev.button_index
    var s=n.g.screen
    if n.page!="play" or n.menu:
        if not ev.pressed:return
        if n.focus!="":
            if b==JOY_BUTTON_B:
                release_field(n)
                return
            if b==JOY_BUTTON_A:
                _finish_edit(n)
                return
            if b in Pad.DIRECTIONS:release_field(n,true)
        if b==JOY_BUTTON_B or (b==JOY_BUTTON_START and n.menu):
            _back(n)
        elif b==JOY_BUTTON_A:
            if s.hitboxes.has(s.selected):n.choose(s.selected)
            else:_accept(n)
        elif b in Pad.DIRECTIONS and not s.hitboxes.is_empty():
            var keys:Array=s.hitboxes.keys()
            var step:=1 if b in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN] else -1
            s.selected=keys[posmod(keys.find(s.selected)+step,keys.size())]
        return
    if not ev.pressed:
        _lift(n,"pad"+str(b),b==JOY_BUTTON_A)
        return
    if b==JOY_BUTTON_DPAD_RIGHT and sprint:n.action("switch")
    elif b in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:n.action("route",n.route+(1 if b==JOY_BUTTON_DPAD_RIGHT else -1))
    elif b in Pad.BUTTONS:_press(n,Pad.BUTTONS[b],"pad"+str(b))

func _back(n)->void:
    match n.page:
        "browse":n.choose("offline")
        "connecting":n.choose("cancel")
        "room","end":n.choose("leave")
        "play":n.toggle_menu()

func _target(n)->String:
    return n.code.strip_edges() if n.internet else n.address

func _finish_edit(n)->void:
    var saved:String=n.focus
    release_field(n,true)
    if saved in ["address","code"] and _target(n)!="":n.choose("join")

func _accept(n)->void:
    if n.page=="browse":n.choose("join" if _target(n)!="" else "host")
    elif n.page in ["room","end"]:n.choose("start" if n.hosting else "ready")
    elif n.menu:n.choose("confirm_leave" if n.confirm_leave else "resume")

func handle(n,ev:InputEvent)->void:
    var g=n.g
    var menu:bool=n.page!="play" or n.menu
    if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
        if ev is InputEventJoypadButton and ev.pressed:
            g.pad.device=ev.device
            g.pad.active=true
        _pad(n,ev)
        return
    g.pad.keyboard(g,ev)
    if not g.pad.active:
        sprint=false
        stick=Vector2.ZERO
        look=Vector2.ZERO
    if ev is InputEventMouseMotion:
        if menu:g.screen.update_cursor(ev.position)
        else:
            var delta:Vector2=ev.screen_relative if ev.screen_relative.length_squared()>0 else ev.relative
            _turn(n,delta*.0028*g.aim_sensitivity)
        return
    if ev is InputEventScreenTouch and ev.pressed and menu:
        n.choose(g.screen.hit(ev.position))
        return
    if ev is InputEventMouseButton:
        if menu:
            if not ev.pressed:return
            if ev.button_index==MOUSE_BUTTON_LEFT:
                n.choose(g.screen.hit(ev.position))
                g.get_viewport().set_input_as_handled()
            elif n.page=="browse" and not n.internet and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                n.choose("next" if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else "prev")
            return
        if not ev.pressed:
            if ev.button_index==MOUSE_BUTTON_LEFT:_lift(n,"mouse",true)
            return
        match ev.button_index:
            MOUSE_BUTTON_LEFT:_press(n,"main","mouse")
            MOUSE_BUTTON_RIGHT:n.action("alt")
            MOUSE_BUTTON_MIDDLE:n.action("switch")
            MOUSE_BUTTON_WHEEL_DOWN:n.action("route",n.route+1)
            MOUSE_BUTTON_WHEEL_UP:n.action("route",n.route-1)
        return
    if not ev is InputEventKey or ev.echo:return
    var k:Key=ev.keycode
    if n.focus!="":
        if not ev.pressed:return
        if k in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_TAB]:
            var saved:String=n.focus
            g.get_viewport().set_input_as_handled()
            if k==KEY_TAB:
                var fields:=["nickname","pin","code" if n.internet else "address"] if n.page=="browse" else ["level_0","level_1"]
                edit(n,fields[posmod(fields.find(saved)+(-1 if ev.shift_pressed else 1),fields.size())])
            elif k==KEY_ESCAPE:release_field(n)
            else:_finish_edit(n)
        return
    if not ev.pressed:
        if not menu:_lift(n,str(k),k==KEY_J)
        return
    if k==KEY_F11:
        g.toggle_fullscreen()
        return
    if k==KEY_ESCAPE:
        _back(n)
        return
    if k==KEY_M:
        g.sound_on=not g.sound_on
        g.audio.set_enabled(g.sound_on)
        n.notice("声音已开启" if g.sound_on else "已静音")
        return
    if menu:
        if k in [KEY_ENTER,KEY_KP_ENTER]:_accept(n)
        elif k==KEY_TAB and n.page=="browse":edit(n,"nickname")
        elif n.menu and not n.confirm_leave and k>=KEY_1 and k<=KEY_6:
            n.action("slot",g.zone_player(g.human.team,k-KEY_0).uid)
        return
    g.bindings.note_movement(ev.physical_keycode)
    var code=g.bindings.codes.find_key(k)
    if code!=null:_press(n,code,str(k))
    elif k>=KEY_0 and k<=KEY_5:n.action("route",k-KEY_0)
    elif k==KEY_SPACE:_press(n,"jump",str(k))
    elif k==KEY_J:_press(n,"main",str(k))
    elif k==KEY_H:n.action("assist")
    elif k==KEY_G:n.action("look")

extends SceneTree
## Drive the production scene through the same keyboard, buttons and mouse
## deltas as a player. Keep QA independent of the local scoreboard and cursor.
const Game=preload("res://match.gd")
const OUT="res://../../.volley-tools/"
# Physical controllers can be in use by another game during a rendered run.
# Keep the injected joy events (virtual ids 71 and 72) and the normal dispatcher.
class FixtureGame extends Game:
    func _input(event:InputEvent)->void:
        if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.device in Input.get_connected_joypads():return
        super._input(event)

    func _ready()->void:
        super._ready()
        if Input.joy_connection_changed.is_connected(_pad_connection):
            Input.joy_connection_changed.disconnect(_pad_connection)

var g=FixtureGame.new()
var failures:=0
var held:Dictionary={}
func _initialize()->void:
    call_deferred("run")
func run()->void:pass
# Tests simulate earned points through the same ledger as a real match.
# Never write the user's profile, never bypass the one-point adjustment.
const TRAINED_RANKS=[100,100,160,200,100,100,100,200]
func train_to(n:int,stat:int,target:int)->void:
    var delta:int=target-g.growth.level(n,stat)
    var needed:=maxi(0,delta-g.growth.available(n))
    for j in ceili(needed*.5):
        if g.growth.award(n,"match",true,0)!=2:
            check(false,"could not earn points for "+str(n))
            return
    for j in absi(delta):
        if not g.growth.adjust(n,stat,signi(delta)):
            check(false,"could not allocate single rank for "+str(n))
            return

func setup()->void:
    g.set_meta("qa",true)
    root.add_child(g)
    await process_frame
    await process_frame
func check(ok:bool,msg:String)->void:
    if not ok:
        failures+=1
        print("FAIL ",msg)
func key(k:Key,down:bool)->void:
    if held.has(k)==down:return
    if down:held[k]=true
    else:held.erase(k)
    var ev:=InputEventKey.new()
    ev.keycode=k
    ev.physical_keycode=k
    ev.pressed=down
    Input.parse_input_event(ev)
    Input.flush_buffered_events()
func tap(k:Key)->void:
    key(k,true)
    key(k,false)
func motion(x:float,y:float)->void:
    var m:=InputEventMouseMotion.new()
    m.relative=root.get_final_transform().basis_xform(Vector2(x,y))
    Input.parse_input_event(m)
    Input.flush_buffered_events()
func button(down:bool,which:MouseButton=MOUSE_BUTTON_LEFT,where:Vector2=Vector2.ZERO)->void:
    var ev:=InputEventMouseButton.new()
    ev.button_index=which
    ev.position=root.get_final_transform()*where
    ev.pressed=down
    Input.parse_input_event(ev)
    Input.flush_buffered_events()
func click(which:MouseButton=MOUSE_BUTTON_LEFT)->void:
    button(true,which)
    button(false,which)
func ui(code:String)->void:
    await process_frame
    await process_frame
    if not g.screen.hitboxes.has(code):
        check(false,"button not found "+code)
        return
    var where:Vector2=g.screen.hitboxes[code].get_center()*g.screen.unit+g.screen.origin
    button(true,MOUSE_BUTTON_LEFT,where)
    button(false,MOUSE_BUTTON_LEFT,where)
    await process_frame
func grab(file:String)->void:
    for i in 3:await RenderingServer.frame_post_draw
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
    var img:=root.get_texture().get_image()
    var err:=img.save_png(ProjectSettings.globalize_path(OUT+file+".png"))
    check(err==OK,"screenshot "+file)
    print("image ",file," ",img.get_size()," ",g.phase," ",g.stage_time)
func done()->void:
    await finish_fixture()

func finish_fixture()->void:
    print("Failures: ",failures)
    Engine.time_scale=1.
    g.scene_alive=false
    g.audio.silence()
    var until:=Time.get_ticks_msec()+160
    while Time.get_ticks_msec()<until:
        OS.delay_msec(4)
        await process_frame
    quit(1 if failures else 0)

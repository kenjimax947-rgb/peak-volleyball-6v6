extends Node3D
## A short exposure of the actual trajectory. Replays use their own snapshots
## so a block or landing cannot leave the old trail over the next flight.
const MAX_POINTS=24
var _trail:MeshInstance3D
var bursts
var blocking_hit:=false
var block_height:=.0
var _blue:=false
var _surface:=ImmediateMesh.new()
var _material:=StandardMaterial3D.new()
var _flight:=-1
var _history:Array[Vector3]=[]
var _power:=.0
var _heavy:=false
var _time:=-5.
var last_speed:=.0
var title:=""
var power_hit:=false
var _axis:=Vector3.FORWARD

func _ready()->void:
    _trail=MeshInstance3D.new()
    _trail.mesh=_surface
    add_child(_trail)
    bursts=preload("res://impact_burst.gd").new()
    add_child(bursts)
    _material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    _material.cull_mode=BaseMaterial3D.CULL_DISABLED
    _material.vertex_color_use_as_albedo=true
    _material.no_depth_test=false
    _trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _trail.visible=false

func pulse(fx:Dictionary,at:float)->void:
    bursts.add(fx,at)

func clear_pulses()->void:
    bursts.reset()

func reset()->void:
    _history.clear()
    _flight=-1
    _time=-5.
    _power=.0
    _heavy=false
    last_speed=.0
    title=""
    power_hit=false
    blocking_hit=false
    _blue=false
    clear_pulses()
    _trail.visible=false
    _surface.clear_surfaces()

func start(g,event:Dictionary)->void:
    var speed:float=event.v.length()
    if event.move not in ["spike","block"]:return
    var is_block:bool=event.move=="block"
    if not is_block and speed<16. and event.get("timing","")=="":return
    _blue=is_block
    _flight=g.ball.flight_id
    _axis=event.v.normalized()
    _history.clear()
    _history.append(event.at)
    var measured:float=event.incoming.length() if is_block else speed
    _power=smoothstep(7. if is_block else 13.,25. if is_block else 31.,measured)
    _heavy=not is_block and event.get("take","")=="power" and speed*3.6>=86.
    if event.id==g.active:
        last_speed=measured*3.6
        _time=g.clock
        blocking_hit=is_block
        power_hit=not is_block and event.get("take","")=="power"
        if is_block:
            block_height=event.at.y
            title="拦网来球"
            return
        title="重扣" if power_hit else "切扣" if event.take=="cut" else g.human.stroke_result
        if event.get("timing","")!="":title=event.timing
        if title=="":title="扣球"

func age(g)->float:
    return g.clock-_time if not g.replaying and not g.learning else 5.

func landed(g)->bool:
    return (not g.replaying and not g.learning and g.phase=="dead" and g.player_contact()
        and g.last_kind in ["spike","tip","block"] and g.last_floor.is_finite())

func measured_landing(g)->bool:
    return landed(g) and g.last_kind=="spike" and absf(g.last_touch_time-_time)<.001

func pinned(g)->bool:
    return (measured_landing(g) and not g.last_was_net and g.winner==g.human.team
        and last_speed>=80. and g.last_floor.z>=-3. and g.floor_incoming.y<-12.)

func contact_shape(g)->void:
    if g.ball.skin==null:return
    # Only the leather deforms. The rigid body's radius, orientation and
    # impulse remain unchanged. A fast ball regains its shape in two frames.
    var skin:Node3D=g.ball.skin
    var t:float=g.clock-g.last_touch_time
    if g.replaying or g.phase!="live" or _flight!=g.ball.flight_id or t<0. or t>.044 or _axis.length_squared()<.5:
        skin.basis=Basis.IDENTITY
        return
    var compression:=.173*_power*(1.-smoothstep(.0,.044,t))
    var across:=1./sqrt(1.-compression)
    var normal:Vector3=g.ball.basis.inverse()*_axis
    var frame:=Basis.looking_at(normal,Vector3.UP if absf(normal.y)<.95 else Vector3.RIGHT)
    skin.basis=frame.scaled_local(Vector3(across,across,1.-compression))*frame.transposed()

func kick(g)->float:
    var t:=age(g)
    var jolt:=.0
    if t>=0. and t<.21:
        jolt=sin(t*PI/.089)*exp(-t*16.)*smoothstep(38.,89. if blocking_hit else 108.,last_speed)
    if landed(g) and g.phase_time<.17:
        jolt+=.38*smoothstep(5.,20.,-g.floor_incoming.y)*sin(g.phase_time*PI/.096)*exp(-g.phase_time*12.)
    return jolt

func trace(g)->void:
    if _flight<0:return
    if g.phase!="live" or g.last_was_net or _flight!=g.ball.flight_id:
        _flight=-1
        _history.clear()
        _trail.visible=false
        return
    if _history[-1].distance_squared_to(g.ball.position)>.001:
        _history.append(g.ball.position)
        if _history.size()>MAX_POINTS:_history.pop_front()

func record_trail(frame:Dictionary)->void:
    if _flight>=0 and not _history.is_empty():
        frame.trail={"path":_history.duplicate(),"power":_power,"heavy":_heavy,"blue":_blue}

func expose(camera:Camera3D,g)->void:
    bursts.draw_at(g.replay_time if g.replaying else g.clock,camera)
    _trail.visible=false
    if g.replaying:
        # An early F6 can hold the last landing pose for several frames.
        if g.replay_time>=g.last_rally[-1].time-g.last_rally[0].time:return
        var frame:Dictionary=g.last_rally[g.replay_index]
        if not frame.has("trail"):return
        var shot:Dictionary=frame.trail
        var points:Array[Vector3]=shot.path.duplicate()
        if points[-1].distance_squared_to(g.ball.position)>.0001:points.append(g.ball.position)
        _draw_trail(camera,points,shot.power,shot.heavy,shot.blue)
    elif g.phase=="live" and _flight>=0:
        _draw_trail(camera,_history,_power,_heavy,_blue)

func _draw_trail(camera:Camera3D,points:Array[Vector3],strength:float,heavy:bool,blue:bool)->void:
    if points.size()<2:return
    _surface.clear_surfaces()
    var tip:=points[-1]
    var base:Vector3=tip
    if heavy:strength=.54+.46*strength
    elif not blue:strength=sqrt(strength)*.85
    var length_m:=(.61+2.13*strength)*(.58 if blue else 1.)
    var traveled:=.0
    var strip:=PackedVector3Array([tip])
    var u:=PackedFloat32Array([.0])
    for k in range(points.size()-2,-1,-1):
        var delta:=points[k]-base
        var piece:=minf(delta.length(),length_m-traveled)
        if piece<.0001:break
        base+=delta.normalized()*piece
        traveled+=piece
        strip.append(base)
        u.append(traveled/length_m)
        if traveled>=length_m-.001:break
    if traveled<.099:return
    _trail.visible=true
    var direction:Vector3=base.direction_to(tip)
    var wing:=direction.cross(camera.global_position-tip).normalized()
    if wing.length_squared()<.1:wing=camera.global_basis.x
    # Reduce the core opacity when looking directly down the flight path.
    var side_view:=direction.cross(tip.direction_to(camera.global_position)).length()
    var exposure:=strength*lerpf(.28,1.,smoothstep(.025,.28,side_view))
    _surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_material)
    var outer:=Color("34cdff") if blue else Color("ff5c0a") if heavy else Color("ff9416")
    var core:=Color("cfffff") if blue else Color("fff3bf")
    for layer in range(5 if heavy else 4):
        var w:float=[.108,.037,.012,.009,.20][layer]
        var color:=core if layer in [1,2] else outer
        var alpha:float=[.79,.94,.81,.78,.19][layer]
        for j in range(1,strip.size()):
            for index in [0,1,2,2,1,3]:
                var p:int=j-1+int(index>=2)
                var fraction:float=clampf(1.-u[p]*length_m/traveled,0.,1.)
                var shift:float=(.13+.18*u[p]*strength)*(1. if layer==2 else -1.) if layer in [2,3] else .0
                var off:=wing*(shift+w*fraction*(1. if index%2==0 else -1.))
                color.a=alpha*fraction*exposure
                _surface.surface_set_color(color)
                _surface.surface_add_vertex(strip[p]+off)
    _surface.surface_end()

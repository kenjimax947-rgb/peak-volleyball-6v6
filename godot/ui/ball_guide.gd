extends RefCounted
## Draw in the same safe rectangle as the scoreboard, bottom action and map.
## Direction comes from camera-local coordinates, even behind the near plane.
const Air=preload("res://air.gd")
const AREA=Rect2(28,35,1544,830)
const GOLD=Color("ffe565")
const SHADOW=Color("041224c9")
const HOT=Color("ff836c")

func safe_arrow(dir:Vector2,card:Rect2=Rect2())->Vector2:
    var p:=Vector2(800,450)+dir*minf(721./maxf(.001,absf(dir.x)),333./maxf(.001,absf(dir.y)))
    if p.x<532. and p.y<312.:p.y=312.
    if p.x>1330. and p.y<348.:p.y=348.
    if card.has_area() and p.x>card.position.x-45. and p.y<card.end.y+50.:
        if p.y<card.position.y-45. and p.x<1330.:p.x=card.position.x-45.
        else:p.y=card.end.y+50.
    if p.y>652. and p.x>=346. and p.x<=1254.:p.y=652.
    if p.y>674.:p.y=674.
    return p

func track(o)->void:
    var g=o.g
    var cam:Camera3D=g.view.camera
    var at:Vector3=g.ball.position
    var behind:=cam.is_position_behind(at)
    var pos:Vector2=o._world(at) if not behind else Vector2.INF
    var highlight:bool=g.preferences.high_visibility
    var card:Rect2=o.plan_hud.occupied if g.mode=="match" and not g.online_active else Rect2()
    var in_map:=Rect2(1370,24,186,301).has_point(pos) or (card.has_area() and card.grow(12.).has_point(pos))
    if behind or not Rect2(-o.origin/o.unit,o.size/o.unit).grow(-16.).has_point(pos) or in_map:
        var local:=cam.to_local(at)
        var dir:=Vector2(local.x,-local.y)
        dir=dir.normalized() if dir.length()>.01 else Vector2.DOWN
        var tip:=safe_arrow(dir,card)
        var wing:=Vector2(-dir.y,dir.x)
        var base:=tip-dir*15.
        o.draw_circle(base,33. if highlight else 27.,SHADOW,true,-1,true)
        o.draw_colored_polygon(PackedVector2Array([tip+dir*10.,tip-dir*10.+wing*12.,tip-dir*10.-wing*12.]),GOLD)
        o.draw_circle(tip-dir*26.,8.5,GOLD,true,-1,true)
        if behind and highlight and (g.preferences.guide==2 or g.matches<3 and not g.completed_training) and g.phase in ["ready","toss"] and not g.serving():
            var anchor:=base+Vector2(101. if base.x<800. else -101.,.0)
            o._rect(anchor.x-64.,anchor.y-19.,128,38,SHADOW,7.)
            o._txt("球在身后",anchor.x,anchor.y,20,GOLD,o.bold,1)
        return
    var d:=cam.position.distance_to(at)
    if not highlight or d<.165:return
    if d<1. and not g.focus:return
    # The projected radius accounts for the exact zoom, active FOV and depth.
    var depth:=maxf(.06,-cam.to_local(at).z)
    var radius:=clampf(Air.R*o.size.y/(2.*o.unit*tan(deg_to_rad(cam.fov*.5))*depth),6.,128.)+8.
    if d<2. and radius>88.:return
    for i in 4:
        var start:=i*PI*.5+.32
        o.draw_arc(pos,radius,start,start+.94,14,SHADOW,6.,true)
        o.draw_arc(pos,radius,start,start+.94,14,GOLD,3.2,true)

func _route(o,route:Dictionary)->void:
    if not route.has("launch") or route.t<=0.:return
    var cam:Camera3D=o.g.view.camera
    var blocked:bool=route.cross and (route.clearance<.0 or absf(route.net.x)>4.45)
    var color:Color=GOLD if o.g.view.aim_valid else HOT
    var elapsed:=1./120.
    var v:Vector3=route.velocity+Air.FLOOR*elapsed
    var pos:Vector3=route.launch+v*elapsed
    var spin:Vector3=route.spin
    var dt:float=(route.t-elapsed)/24.
    var previous:=Vector2.INF
    # Follow the same drag, spin and launch delay as the Jolt forecast.
    # Stop at the tape for a blocked shot. Never imply a valid crossing.
    for i in 23:
        var a:=Air.FLOOR+Air.aerodynamic(v,spin,elapsed)
        pos+=v*dt+a*(.5*dt*(dt+1./120.))
        v+=a*dt
        spin*=1.-Air.SPIN_LOSS*dt
        elapsed+=dt
        if blocked and route.launch.z*pos.z<=.0:break
        if cam.is_position_behind(pos) or cam.position.distance_to(pos)<.37:continue
        var pt:Vector2=o._world(pos)
        if not AREA.has_point(pt) or Rect2(1370,20,190,305).has_point(pt) or o.plan_hud.occupied.has_point(pt):continue
        if previous.is_finite() and previous.distance_squared_to(pt)<76.:continue
        previous=pt
        var r:float=2.3+.64*sin(float(i)*PI/24.)
        o.draw_circle(pt,r+1.6,Color(SHADOW,.66),true,-1,true)
        o.draw_circle(pt,r,Color(color,.9),true,-1,true)

func reticle(o)->void:
    var g=o.g
    var cam:Camera3D=g.view.camera
    var target:Vector3=g.view.pointer
    if target==Vector3.INF:return
    var route:Dictionary=g.view.aim_route
    if g.preferences.markers==2 and not route.is_empty():_route(o,route)
    var tape:bool=not route.is_empty() and route.cross and route.clearance<.0
    if tape:target=route.net
    if cam.is_position_behind(target):return
    var pt:Vector2=o._world(target)
    if not AREA.has_point(pt) or o.plan_hud.occupied.has_point(pt):return
    var color:Color=GOLD if g.view.aim_valid else HOT
    var radius:=clampf((target.distance_to(cam.position)+1.)*-.9+25.,12.,22.)
    var line:=PackedVector2Array()
    for k in 33:
        var rad:=TAU*float(k)/32.
        line.append(pt+Vector2(cos(rad),sin(rad)*(1. if not g.view.aim_valid else .48))*radius)
    o.draw_polyline(line,SHADOW,7.,true)
    o.draw_polyline(line,color,3.,true)
    if not g.view.aim_valid:
        for i in [-1.,1.]:
            var axis:=Vector2(.46,.46*i)*radius
            o._line(pt-axis,pt+axis,SHADOW,7.)
            o._line(pt-axis,pt+axis,color,3.4)
    else:
        o._line(pt+Vector2(0,-36),pt+Vector2(0,-14),SHADOW,8.)
        o._line(pt+Vector2(0,-36),pt+Vector2(0,-14),color,4.)
        o.draw_circle(pt,5.,SHADOW)
        o.draw_circle(pt,3.,color)
    var note:String=g.view.aim_note
    if tape:
        note="预计触网  ↑ 抬高" if not g.pad.active else "预计触网  ↑ 右摇杆"
    elif g.preferences.guide==2 and g.view.aim_valid and route.get("cross",false):
        note="过网余量  +%d cm"%roundi(route.clearance*100.)
    if note!="" and g.preferences.guide>0:
        var x:=clampf(pt.x,145.,1455.)
        var y:=pt.y-58. if pt.y>=144. else pt.y+57.
        if g.focus and y>=660. and (x<855. or g.assist.swing.choice(g)>=0):y=630.
        o._rect(x-117,y-21,234.,42.,SHADOW,7.)
        o._txt(note,x,y,20,color,o.bold,1)
